// The semantic map's renderer (PLAN's S28b), WebGL2 alone, as the app's Metal renderer draws (`SemanticMapRenderer`):
// every point in one draw call, a round sprite of two of the canvas's own pixels with a soft edge, in its slot of the
// lens's palette, blended over the app's dark ground; drawn when the view changes, never on a clock. The vertex buffer
// is the server's answer as it came, six bytes a point, so the 314,616 points cost 1.9 MB once, on the GPU, and the
// shader reads each point's place from it as the app's reads its own. Since S28c each point's slot under the lens is
// the server's, the kit's colouring, one byte a point in a buffer of its own, and so is a scope's mask, which the
// shader ghosts as the app's does: a point outside the scope grey, at a fixed alpha, and one inside raised to a floor.
// Since S34b a small scope's documents are drawn again over the points as markers, as the app's are (L81): the rows the
// server names (`SemanticMapMarkers.rows`), each a light ring, a gap and a core in the lens's colour at full opacity, at
// the app's twelve points across, in a second program that reads each row's place and slot from the same buffers.
//
// deck.gl was measured first, against the app's policy (no unsafe-eval, no style sheet of its own, no worker from a blob):
// 9.4.1 draws under it, but its scatter of the same points took a median 5.4 ms a frame where this takes 1.2 on the
// owner's Mac's GPU, and 4.9 s where this takes 36 ms under Chromium's software renderer, which CI's browser suite runs
// on, with 17 MB more of the page's heap and 594 KB more of script (docs/DEVLOG.md, Session 28b).
import { type MapCamera, background, cameraScale, markerDiameter, paletteSize, pointSize, type Rgba } from './semanticMapRules';

const vertexShader = `#version 300 es
layout(location = 0) in vec2 position;
layout(location = 1) in uint slot;
layout(location = 2) in uint flags;
uniform vec2 centre;
uniform vec2 scale;
uniform float pointSize;
uniform float scopeActive;
uniform vec4 palette[${paletteSize}];
out vec4 colour;
void main() {
  gl_Position = vec4((position - centre) / scale, 0.0, 1.0);
  gl_PointSize = pointSize;
  colour = palette[min(slot, ${paletteSize - 1}u)];
  if ((flags & 1u) != 0u) {
    float grey = dot(colour.rgb, vec3(0.2126, 0.7152, 0.0722)) * 0.55;
    colour = vec4(grey, grey, grey, 0.16);
  } else if (scopeActive > 0.5) {
    colour.a = max(colour.a, 0.45);
  }
}`;

// Round rather than square, with the app's soft edge: its smoothstep(0.5, 0.35, d), which GLSL leaves undefined with its
// edges reversed, written as the same curve with them in order.
const fragmentShader = `#version 300 es
precision mediump float;
in vec4 colour;
out vec4 fragment;
void main() {
  float d = length(gl_PointCoord - vec2(0.5));
  if (d > 0.5) discard;
  float edge = 1.0 - smoothstep(0.35, 0.5, d);
  fragment = vec4(colour.rgb, colour.a * edge);
}`;

// A small scope's markers (`semanticMapMarkerVertex`): the row's place and its slot's colour, at full opacity under the
// layer's alpha alone, which is 1 here, since the regions lens's slot between regions would leave a marked document as
// dim as the ground; and the size this pass's own.
const markerVertexShader = `#version 300 es
layout(location = 0) in vec2 position;
layout(location = 1) in uint slot;
uniform vec2 centre;
uniform vec2 scale;
uniform float pointSize;
uniform vec4 palette[${paletteSize}];
out vec4 colour;
void main() {
  gl_Position = vec4((position - centre) / scale, 0.0, 1.0);
  gl_PointSize = pointSize;
  colour = vec4(palette[min(slot, ${paletteSize - 1}u)].rgb, 1.0);
}`;

// The marker (`semanticMapMarkerFragment`): a light ring at the rim, a gap that shows the map, and a core in the lens's
// colour; the ring from 0.40 of the sprite, the core to 0.29, each edge smoothed over about a pixel of a 24-pixel marker.
// The app's smoothstep(0.5, 0.47, d) and smoothstep(0.30, 0.27, d), which GLSL leaves undefined with their edges
// reversed, are written as the same curves with them in order.
const markerFragmentShader = `#version 300 es
precision mediump float;
in vec4 colour;
out vec4 fragment;
void main() {
  float d = length(gl_PointCoord - vec2(0.5));
  if (d > 0.5) discard;
  float ring = smoothstep(0.38, 0.41, d) * (1.0 - smoothstep(0.47, 0.5, d));
  float core = 1.0 - smoothstep(0.27, 0.30, d);
  float cover = max(ring, core);
  if (cover <= 0.0) discard;
  vec3 rgb = ring > core ? vec3(0.97, 0.97, 0.98) : colour.rgb;
  fragment = vec4(rgb, cover * colour.a);
}`;

/** The context's settings: an opaque drawing buffer the ground fills, with nothing the map does not use. */
const contextAttributes: WebGLContextAttributes = {
  alpha: false,
  antialias: false,
  depth: false,
  stencil: false,
  preserveDrawingBuffer: false,
  premultipliedAlpha: true,
};

let probed: boolean | undefined;

/** Whether this browser gives WebGL2, asked once of a canvas of its own, which is let go at once. */
export function supportsWebGL2(): boolean {
  if (probed === undefined) {
    try {
      const context = document.createElement('canvas').getContext('webgl2', contextAttributes);
      probed = context !== null;
      context?.getExtension('WEBGL_lose_context')?.loseContext();
    } catch {
      probed = false;
    }
  }
  return probed;
}

/** A program linked from two shaders, which go once it is; a throw, with nothing left made, where it cannot be. */
function link(gl: WebGL2RenderingContext, program: WebGLProgram, vertex: string, fragment: string): void {
  let shaders: WebGLShader[] = [];
  try {
    shaders = [compile(gl, gl.VERTEX_SHADER, vertex)];
    shaders.push(compile(gl, gl.FRAGMENT_SHADER, fragment));
  } catch (error) {
    for (const shader of shaders) gl.deleteShader(shader);
    throw error;
  }
  for (const shader of shaders) gl.attachShader(program, shader);
  gl.linkProgram(program);
  // Linked, the program keeps what it needs: the shaders go now.
  for (const shader of shaders) {
    gl.detachShader(program, shader);
    gl.deleteShader(shader);
  }
  if (!gl.getProgramParameter(program, gl.LINK_STATUS) && !gl.isContextLost()) {
    throw new Error(`The map’s program did not link: ${gl.getProgramInfoLog(program) ?? ''}`);
  }
}

function compile(gl: WebGL2RenderingContext, type: number, source: string): WebGLShader {
  const shader = gl.createShader(type);
  if (!shader) throw new Error('The map’s shader could not be made.');
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS) && !gl.isContextLost()) {
    const log = gl.getShaderInfoLog(shader) ?? '';
    gl.deleteShader(shader);
    throw new Error(`The map’s shader did not compile: ${log}`);
  }
  return shader;
}

/** The marker program's uniforms, which the camera and the lens set as they set the points'. */
interface MarkerUniforms {
  readonly centre: WebGLUniformLocation | null;
  readonly scale: WebGLUniformLocation | null;
  readonly pointSize: WebGLUniformLocation | null;
  readonly palette: WebGLUniformLocation | null;
}

/**
 * One canvas's renderer: its programs, the points', the slots', the scope's and the markers' buffers, and the uniforms the
 * camera sets.
 */
export class SemanticMapRenderer {
  private readonly gl: WebGL2RenderingContext;
  private readonly program: WebGLProgram;
  private readonly buffer: WebGLBuffer;
  private readonly slotBuffer: WebGLBuffer;
  private readonly flagBuffer: WebGLBuffer;
  private readonly vertexArray: WebGLVertexArrayObject;
  private readonly markerProgram: WebGLProgram;
  private readonly markerBuffer: WebGLBuffer;
  private readonly markerVertexArray: WebGLVertexArrayObject;
  private readonly markerUniforms: MarkerUniforms;
  private readonly centre: WebGLUniformLocation | null;
  private readonly scale: WebGLUniformLocation | null;
  private readonly pointSizeAt: WebGLUniformLocation | null;
  private readonly scopeActiveAt: WebGLUniformLocation | null;
  private readonly paletteAt: WebGLUniformLocation | null;
  private count = 0;
  private slotCount = 0;
  private markerCount = 0;

  /** Throws when the canvas gives no WebGL2 or the program cannot be made. */
  constructor(canvas: HTMLCanvasElement, palette: readonly Rgba[]) {
    const gl = canvas.getContext('webgl2', contextAttributes);
    if (!gl) throw new Error('This browser gives no WebGL2.');
    this.gl = gl;
    const program = gl.createProgram();
    const buffer = gl.createBuffer();
    const slotBuffer = gl.createBuffer();
    const flagBuffer = gl.createBuffer();
    const vertexArray = gl.createVertexArray();
    const markerProgram = gl.createProgram();
    const markerBuffer = gl.createBuffer();
    const markerVertexArray = gl.createVertexArray();
    const letGo = () => {
      gl.deleteProgram(program);
      gl.deleteBuffer(buffer);
      gl.deleteBuffer(slotBuffer);
      gl.deleteBuffer(flagBuffer);
      gl.deleteVertexArray(vertexArray);
      gl.deleteProgram(markerProgram);
      gl.deleteBuffer(markerBuffer);
      gl.deleteVertexArray(markerVertexArray);
    };
    if (!program || !buffer || !slotBuffer || !flagBuffer || !vertexArray || !markerProgram || !markerBuffer || !markerVertexArray) {
      letGo();
      throw new Error('The map’s program could not be made.');
    }
    try {
      link(gl, program, vertexShader, fragmentShader);
      link(gl, markerProgram, markerVertexShader, markerFragmentShader);
    } catch (error) {
      letGo();
      throw error;
    }
    this.program = program;
    this.buffer = buffer;
    this.slotBuffer = slotBuffer;
    this.flagBuffer = flagBuffer;
    this.vertexArray = vertexArray;
    this.markerProgram = markerProgram;
    this.markerBuffer = markerBuffer;
    this.markerVertexArray = markerVertexArray;
    gl.useProgram(program);
    gl.bindVertexArray(vertexArray);
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
    // Six bytes a point: x and y as int16, read as floats; the region beside them is the server's, which the slots carry.
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.SHORT, false, 6, 0);
    // A byte a point: the lens's slot.
    gl.bindBuffer(gl.ARRAY_BUFFER, slotBuffer);
    gl.enableVertexAttribArray(1);
    gl.vertexAttribIPointer(1, 1, gl.UNSIGNED_BYTE, 1, 0);
    // A byte a point under a scope, bit 0 out of it; with none, every point in (the attribute's constant 0).
    gl.bindBuffer(gl.ARRAY_BUFFER, flagBuffer);
    gl.vertexAttribIPointer(2, 1, gl.UNSIGNED_BYTE, 1, 0);
    gl.disableVertexAttribArray(2);
    gl.vertexAttribI4ui(2, 0, 0, 0, 0);
    this.paletteAt = gl.getUniformLocation(program, 'palette');
    gl.uniform4fv(this.paletteAt, new Float32Array(palette.flat()));
    this.centre = gl.getUniformLocation(program, 'centre');
    this.scale = gl.getUniformLocation(program, 'scale');
    this.pointSizeAt = gl.getUniformLocation(program, 'pointSize');
    this.scopeActiveAt = gl.getUniformLocation(program, 'scopeActive');
    gl.uniform1f(this.scopeActiveAt, 0);
    // The markers' own vertex array: each marked row's place and slot from the points' buffers, by the rows' indices.
    gl.bindVertexArray(markerVertexArray);
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.SHORT, false, 6, 0);
    gl.bindBuffer(gl.ARRAY_BUFFER, slotBuffer);
    gl.enableVertexAttribArray(1);
    gl.vertexAttribIPointer(1, 1, gl.UNSIGNED_BYTE, 1, 0);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, markerBuffer);
    gl.bindVertexArray(null);
    this.markerUniforms = {
      centre: gl.getUniformLocation(markerProgram, 'centre'),
      scale: gl.getUniformLocation(markerProgram, 'scale'),
      pointSize: gl.getUniformLocation(markerProgram, 'pointSize'),
      palette: gl.getUniformLocation(markerProgram, 'palette'),
    };
    gl.useProgram(markerProgram);
    gl.uniform4fv(this.markerUniforms.palette, new Float32Array(palette.flat()));
    gl.useProgram(program);
    // The app's blending: colour by the source's alpha, coverage by one.
    gl.enable(gl.BLEND);
    gl.blendEquation(gl.FUNC_ADD);
    gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.clearColor(background[0], background[1], background[2], background[3]);
  }

  /** The points, as the server's answer gives them: six bytes each. */
  setPoints(points: ArrayBuffer): void {
    const gl = this.gl;
    gl.bindBuffer(gl.ARRAY_BUFFER, this.buffer);
    gl.bufferData(gl.ARRAY_BUFFER, points, gl.STATIC_DRAW);
    this.count = Math.floor(points.byteLength / 6);
  }

  /** A lens: its slot for every point, as the server gives them, and its palette, which the markers take too. */
  setLens(slots: Uint8Array, palette: readonly Rgba[]): void {
    const gl = this.gl;
    gl.bindBuffer(gl.ARRAY_BUFFER, this.slotBuffer);
    gl.bufferData(gl.ARRAY_BUFFER, slots, gl.STATIC_DRAW);
    this.slotCount = slots.length;
    const colours = new Float32Array(palette.flat());
    gl.useProgram(this.markerProgram);
    gl.uniform4fv(this.markerUniforms.palette, colours);
    gl.useProgram(this.program);
    gl.uniform4fv(this.paletteAt, colours);
  }

  /**
   * A small scope's marked rows, as the server names them, or none to clear them (`setMarkers(rows:)`): a row past the
   * points clears them all, since it would index past the points' buffer.
   */
  setMarkers(rows: readonly number[] | undefined): void {
    const gl = this.gl;
    const count = this.count;
    if (!rows || rows.length === 0 || !rows.every((row) => Number.isInteger(row) && row >= 0 && row < count)) {
      this.markerCount = 0;
      return;
    }
    gl.bindVertexArray(this.markerVertexArray);
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint32Array(rows), gl.STATIC_DRAW);
    gl.bindVertexArray(null);
    this.markerCount = rows.length;
  }

  /** How many markers the renderer draws (`uploadedMarkerCount`). */
  get uploadedMarkerCount(): number {
    return this.markerCount;
  }

  /** A scope's mask, a byte a point, or none for the whole series, which ghosts nothing (`setScopeFlags`). */
  setScope(flags: Uint8Array | undefined): void {
    const gl = this.gl;
    gl.useProgram(this.program);
    gl.bindVertexArray(this.vertexArray);
    // A mask of another length is stale, and draws the map unscoped rather than ghosting the wrong points.
    const scoped = flags !== undefined && flags.length === this.count;
    if (scoped) {
      gl.bindBuffer(gl.ARRAY_BUFFER, this.flagBuffer);
      gl.bufferData(gl.ARRAY_BUFFER, flags, gl.STATIC_DRAW);
      gl.enableVertexAttribArray(2);
    } else {
      gl.disableVertexAttribArray(2);
      gl.vertexAttribI4ui(2, 0, 0, 0, 0);
    }
    gl.uniform1f(this.scopeActiveAt, scoped ? 1 : 0);
  }

  /** How many points the buffer holds. */
  get pointCount(): number {
    return this.count;
  }

  /**
   * Draws every point through `camera` into the canvas's drawing buffer, whose size the caller has set, each point
   * `size` of the buffer's pixels across, the map's own by default; then the markers over them, each `markerSize` of
   * the buffer's pixels across, the app's twelve points in the screen's pixels as the caller gives them.
   */
  draw(camera: MapCamera, size = pointSize, markerSize = markerDiameter): void {
    const gl = this.gl;
    if (gl.isContextLost()) return;
    const width = gl.drawingBufferWidth;
    const height = gl.drawingBufferHeight;
    gl.viewport(0, 0, width, height);
    gl.useProgram(this.program);
    gl.bindVertexArray(this.vertexArray);
    const [scaleX, scaleY] = cameraScale(camera, height > 0 ? width / height : 1);
    gl.uniform2f(this.centre, camera.centre[0], camera.centre[1]);
    gl.uniform2f(this.scale, scaleX, scaleY);
    gl.uniform1f(this.pointSizeAt, size);
    gl.clear(gl.COLOR_BUFFER_BIT);
    // Points are drawn once each has its slot: never with a lens of another count.
    if (this.count === 0 || this.slotCount !== this.count) return;
    gl.drawArrays(gl.POINTS, 0, this.count);
    if (this.markerCount === 0) return;
    // The marked rows again, over everything, by their indices into the same buffers, at this pass's size.
    gl.useProgram(this.markerProgram);
    gl.bindVertexArray(this.markerVertexArray);
    gl.uniform2f(this.markerUniforms.centre, camera.centre[0], camera.centre[1]);
    gl.uniform2f(this.markerUniforms.scale, scaleX, scaleY);
    gl.uniform1f(this.markerUniforms.pointSize, markerSize);
    gl.drawElements(gl.POINTS, this.markerCount, gl.UNSIGNED_INT, 0);
    gl.bindVertexArray(this.vertexArray);
    gl.useProgram(this.program);
  }

  /** The largest drawing buffer the context allows a side of. */
  get maximumSide(): number {
    const dimensions = this.gl.getParameter(this.gl.MAX_VIEWPORT_DIMS) as Int32Array | null;
    return dimensions ? Math.min(dimensions[0] ?? 4096, dimensions[1] ?? 4096) : 4096;
  }

  /** Gives the context back to the browser at once, after `dispose()`, for a canvas drawn once and let go: a figure's plate. */
  release(): void {
    this.gl.getExtension('WEBGL_lose_context')?.loseContext();
  }

  /** Lets go of what the renderer made on the GPU. */
  dispose(): void {
    const gl = this.gl;
    if (gl.isContextLost()) return;
    gl.deleteBuffer(this.buffer);
    gl.deleteBuffer(this.slotBuffer);
    gl.deleteBuffer(this.flagBuffer);
    gl.deleteVertexArray(this.vertexArray);
    gl.deleteProgram(this.program);
    gl.deleteBuffer(this.markerBuffer);
    gl.deleteVertexArray(this.markerVertexArray);
    gl.deleteProgram(this.markerProgram);
  }
}
