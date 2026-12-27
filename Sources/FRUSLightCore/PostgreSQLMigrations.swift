// The PostgreSQL store's numbered, forward-only migrations (PLAN's S14d): app.db's, in PostgreSQL's SQL.

/// The statements of each migration of the PostgreSQL store, by the numbers app.db's carry: migration
/// n makes in PostgreSQL what `UserStoreMigrations.all[n - 1]` makes in app.db, so the two stores
/// hold the same tables at the same number, which the conformance suite checks against
/// `UserStoreSchema`. Each runs in a transaction of its own. Never edit one that has shipped: add
/// another beside app.db's.
///
/// A value is kept as app.db keeps it, so that one SQL text serves both stores: a text, a UUID, a date
/// or JSON as `TEXT` with the "C" collation, which orders and compares bytes as SQLite does; an
/// integer or a `Bool` as `BIGINT`, a `Bool` as 0 or 1; a real as `DOUBLE PRECISION`; bytes as
/// `BYTEA`. Each of the 24 tables carries `rowid`, the number SQLite gives a row, which the export
/// reads as the order the store took its rows in. `user_search` is not here: search reads FTS5, in
/// the store's local SQLite copy (`PostgreSQLUserStore`).
enum PostgreSQLMigrations {
    static let all: [[String]] = [one, two, three, four, five, six, seven, eight, nine, ten, eleven, twelve, thirteen, fourteen]

    /// S2's: the single user, and corrections as override rows.
    static let one = [
        """
        CREATE TABLE users (
            user_id TEXT COLLATE "C" PRIMARY KEY,
            display_name TEXT COLLATE "C" NOT NULL,
            created_at TEXT COLLATE "C" NOT NULL
        )
        """,
        """
        INSERT INTO users (user_id, display_name, created_at)
            VALUES ('owner', 'Owner', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))
        """,
        """
        CREATE TABLE index_corrections (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            volume_id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            field TEXT COLLATE "C" NOT NULL,
            value TEXT COLLATE "C" NOT NULL,
            recorded_by TEXT COLLATE "C" NOT NULL REFERENCES users (user_id),
            recorded_at TEXT COLLATE "C" NOT NULL,
            PRIMARY KEY (volume_id, document_id, field)
        )
        """,
    ]

    /// S14a's: a table for each of the 23 model types, as `UserStoreSchema` describes them at
    /// `2767a128`, and the indexes their screens read them by. `index_corrections`' rows become
    /// classification overrides, as in app.db.
    static let two = [
        """
        CREATE TABLE notes (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            body_text TEXT COLLATE "C" NOT NULL,
            rich_text BYTEA,
            project_ids TEXT COLLATE "C" NOT NULL,
            user_tag_ids TEXT COLLATE "C" NOT NULL,
            selected_summary_ids TEXT COLLATE "C" NOT NULL,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE highlights (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            start_offset BIGINT NOT NULL,
            end_offset BIGINT NOT NULL,
            color_tag TEXT COLLATE "C" NOT NULL,
            note_id TEXT COLLATE "C",
            selected_text TEXT COLLATE "C" NOT NULL,
            rendering_version TEXT COLLATE "C" NOT NULL,
            created_at TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE tags (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE tag_assignments (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            tag_id TEXT COLLATE "C" NOT NULL,
            created_at TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE collections (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            note TEXT COLLATE "C",
            subtitle TEXT COLLATE "C",
            author_line TEXT COLLATE "C",
            introduction_text TEXT COLLATE "C",
            introduction_rich_text BYTEA,
            include_colophon BIGINT NOT NULL,
            include_project_provenance BIGINT NOT NULL,
            include_method_appendix BIGINT NOT NULL,
            project_ids TEXT COLLATE "C" NOT NULL,
            saved_search_id TEXT COLLATE "C",
            default_body_depth TEXT COLLATE "C" NOT NULL,
            footnote_style TEXT COLLATE "C" NOT NULL,
            include_footnotes BIGINT,
            include_source_note BIGINT,
            toc_style TEXT COLLATE "C" NOT NULL,
            apply_highlights BIGINT NOT NULL,
            include_notes BIGINT NOT NULL,
            include_word_cloud BIGINT NOT NULL,
            default_include_headnote BIGINT NOT NULL,
            summary_prompt_id TEXT COLLATE "C",
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE collection_entries (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            collection_id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            title_override TEXT COLLATE "C",
            sort_order BIGINT NOT NULL,
            level BIGINT NOT NULL,
            research_note_id TEXT COLLATE "C",
            selected_note_ids TEXT COLLATE "C" NOT NULL,
            body_depth_override TEXT COLLATE "C",
            apply_highlights_override BIGINT,
            include_notes_override BIGINT,
            include_source_note_override BIGINT,
            include_footnotes_override BIGINT,
            summary_prompt_id_override TEXT COLLATE "C",
            selected_highlight_ids TEXT COLLATE "C" NOT NULL,
            include_related_documents BIGINT,
            include_headnote BIGINT,
            headnote_summary_id TEXT COLLATE "C",
            excerpt_start BIGINT,
            excerpt_end BIGINT,
            excerpt_rendering_version TEXT COLLATE "C",
            excerpt_color_tag TEXT COLLATE "C",
            kind TEXT COLLATE "C" NOT NULL,
            generated_block_type TEXT COLLATE "C",
            text TEXT COLLATE "C",
            rich_text BYTEA,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE projects (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            research_question TEXT COLLATE "C",
            default_date_range_start TEXT COLLATE "C",
            default_date_range_end TEXT COLLATE "C",
            default_subject_tag_ids TEXT COLLATE "C" NOT NULL,
            default_country_tag_ids TEXT COLLATE "C" NOT NULL,
            lead_axis_weights TEXT COLLATE "C",
            default_user_tag_ids TEXT COLLATE "C" NOT NULL,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE project_leads (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            project_id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            aggregate_score DOUBLE PRECISION NOT NULL,
            contributing_seed_keys TEXT COLLATE "C" NOT NULL,
            header TEXT COLLATE "C" NOT NULL,
            document_number TEXT COLLATE "C",
            is_editorial_note BIGINT NOT NULL,
            first_surfaced_at TEXT COLLATE "C" NOT NULL,
            last_computed_at TEXT COLLATE "C" NOT NULL,
            dismissed BIGINT NOT NULL,
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE saved_searches (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            query_text TEXT COLLATE "C" NOT NULL,
            phrase_text TEXT COLLATE "C" NOT NULL,
            prefix_wildcard TEXT COLLATE "C" NOT NULL,
            boolean_mode_raw TEXT COLLATE "C" NOT NULL,
            excluded_terms_csv TEXT COLLATE "C" NOT NULL,
            scope_flags BIGINT NOT NULL,
            date_range_start TEXT COLLATE "C",
            date_range_end TEXT COLLATE "C",
            subject_tag_ids_csv TEXT COLLATE "C" NOT NULL,
            document_type_filter_raw TEXT COLLATE "C" NOT NULL,
            person_ref TEXT COLLATE "C" NOT NULL,
            sort_order TEXT COLLATE "C" NOT NULL,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            parameters_data TEXT COLLATE "C",
            freshness_data TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE working_corpora (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            document_keys TEXT COLLATE "C" NOT NULL,
            captured_at TEXT COLLATE "C",
            source_query TEXT COLLATE "C",
            source_description TEXT COLLATE "C",
            indexed_volume_count_at_capture BIGINT,
            was_truncated_at_capture BIGINT,
            total_match_count_at_capture BIGINT,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE volume_scopes (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            volume_ids TEXT COLLATE "C" NOT NULL,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE trail_reading (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            display_title TEXT COLLATE "C",
            project_id TEXT COLLATE "C",
            accessed_at TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE trail_search (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            query_text TEXT COLLATE "C" NOT NULL,
            result_count BIGINT NOT NULL,
            project_id TEXT COLLATE "C",
            executed_at TEXT COLLATE "C",
            loaded_count BIGINT,
            match_count BIGINT,
            fetch_limit BIGINT,
            indexed_volume_count BIGINT,
            scope_signature TEXT COLLATE "C",
            applied_corpus_id TEXT COLLATE "C",
            rendered_expression TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE trail_export (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            format TEXT COLLATE "C" NOT NULL,
            document_count BIGINT NOT NULL,
            collection_name TEXT COLLATE "C",
            project_id TEXT COLLATE "C",
            exported_at TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE visit_plans (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            inquiry_text TEXT COLLATE "C",
            project_ids TEXT COLLATE "C" NOT NULL,
            tiers_data TEXT COLLATE "C",
            deliverable_toggles_data TEXT COLLATE "C",
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE visit_documents (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            plan_id TEXT COLLATE "C" NOT NULL,
            document_key TEXT COLLATE "C" NOT NULL,
            include_source BIGINT NOT NULL,
            include_external_refs BIGINT NOT NULL,
            state_data BYTEA,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE visit_targets (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            plan_id TEXT COLLATE "C" NOT NULL,
            target_key TEXT COLLATE "C" NOT NULL,
            tier_id TEXT COLLATE "C",
            included BIGINT NOT NULL,
            user_note TEXT COLLATE "C",
            state_data BYTEA,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE summaries (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            prompt_id TEXT COLLATE "C" NOT NULL,
            response_text TEXT COLLATE "C" NOT NULL,
            response_format TEXT COLLATE "C" NOT NULL,
            was_chunked BIGINT NOT NULL,
            authorship TEXT COLLATE "C",
            is_headnote_draft BIGINT NOT NULL,
            source_content_hash TEXT COLLATE "C",
            project_id TEXT COLLATE "C",
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE prompts (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            prompt_text TEXT COLLATE "C" NOT NULL,
            response_format TEXT COLLATE "C" NOT NULL,
            is_standard BIGINT NOT NULL,
            schema TEXT COLLATE "C",
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE annotation_reviews (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            annotation_type TEXT COLLATE "C" NOT NULL,
            annotation_id TEXT COLLATE "C",
            volume_id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            content_hash TEXT COLLATE "C" NOT NULL,
            change_kind TEXT COLLATE "C",
            reviewed_at TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        CREATE TABLE preferences (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            created_at TEXT COLLATE "C" NOT NULL,
            updated_at TEXT COLLATE "C" NOT NULL,
            wc_min_length BIGINT NOT NULL,
            wc_min_count BIGINT NOT NULL,
            wc_fold_plurals BIGINT NOT NULL,
            wc_filter_markings BIGINT NOT NULL,
            wc_exclude_boilerplate BIGINT NOT NULL,
            wc_global_stopwords_json TEXT COLLATE "C" NOT NULL,
            wc_lens_stopwords_json TEXT COLLATE "C" NOT NULL,
            citation_style_raw TEXT COLLATE "C" NOT NULL,
            default_document_mode_raw TEXT COLLATE "C" NOT NULL,
            research_logging_enabled BIGINT NOT NULL,
            list_order_json TEXT COLLATE "C" NOT NULL,
            PRIMARY KEY (user_id)
        )
        """,
        """
        CREATE TABLE person_overrides (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            id TEXT COLLATE "C" NOT NULL,
            kind TEXT COLLATE "C" NOT NULL,
            volume_id_a TEXT COLLATE "C" NOT NULL,
            ref_a TEXT COLLATE "C" NOT NULL,
            volume_id_b TEXT COLLATE "C",
            ref_b TEXT COLLATE "C",
            created_at TEXT COLLATE "C",
            PRIMARY KEY (id)
        )
        """,
        """
        CREATE TABLE classification_overrides (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            is_editorial_note BIGINT NOT NULL,
            parsed_is_editorial_note BIGINT NOT NULL,
            created_at TEXT COLLATE "C",
            PRIMARY KEY (id)
        )
        """,
        "CREATE INDEX notes_by_document ON notes (user_id, volume_id, document_id)",
        "CREATE INDEX highlights_by_document ON highlights (user_id, volume_id, document_id)",
        "CREATE INDEX tag_assignments_by_document ON tag_assignments (user_id, volume_id, document_id)",
        "CREATE INDEX tag_assignments_by_tag ON tag_assignments (user_id, tag_id)",
        "CREATE INDEX collection_entries_by_collection ON collection_entries (user_id, collection_id, sort_order)",
        "CREATE INDEX project_leads_by_project ON project_leads (user_id, project_id)",
        "CREATE INDEX trail_reading_by_time ON trail_reading (user_id, accessed_at)",
        "CREATE INDEX trail_search_by_time ON trail_search (user_id, executed_at)",
        "CREATE INDEX trail_export_by_time ON trail_export (user_id, exported_at)",
        "CREATE INDEX visit_documents_by_plan ON visit_documents (user_id, plan_id)",
        "CREATE INDEX visit_targets_by_plan ON visit_targets (user_id, plan_id)",
        "CREATE INDEX summaries_by_document ON summaries (user_id, volume_id, document_id)",
        "CREATE INDEX annotation_reviews_by_document ON annotation_reviews (user_id, volume_id, document_id)",
        "CREATE INDEX classification_overrides_by_document ON classification_overrides (volume_id, document_id)",
        """
        INSERT INTO classification_overrides
            (id, volume_id, document_id, is_editorial_note, parsed_is_editorial_note, created_at)
        SELECT
            upper(gen_random_uuid()::text),
            volume_id,
            document_id,
            CASE WHEN value IN ('1', 'true') THEN 1 ELSE 0 END,
            CASE WHEN value IN ('1', 'true') THEN 0 ELSE 1 END,
            to_char(recorded_at::timestamptz AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
        FROM index_corrections
        WHERE field = 'is_editorial_note'
        ORDER BY recorded_at, rowid
        """,
        "DROP TABLE index_corrections",
    ]

    /// S17f's: the project each user works in, as app.db's migration 3 keeps it.
    static let three = [
        #"ALTER TABLE users ADD COLUMN active_project_id TEXT COLLATE "C""#,
    ]

    /// S20b's: local accounts, as app.db's migration 4 keeps them.
    static let four = [
        #"ALTER TABLE users ADD COLUMN password_hash TEXT COLLATE "C""#,
        #"ALTER TABLE users ADD COLUMN role TEXT COLLATE "C" NOT NULL DEFAULT 'reader' CHECK (role IN ('reader', 'curator', 'admin'))"#,
        #"ALTER TABLE users ADD COLUMN disabled_at TEXT COLLATE "C""#,
        #"ALTER TABLE users ADD COLUMN last_sign_in_at TEXT COLLATE "C""#,
        "UPDATE users SET role = 'admin' WHERE user_id = 'owner'",
        """
        CREATE TABLE sessions (
            session_id TEXT COLLATE "C" PRIMARY KEY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            created_at TEXT COLLATE "C" NOT NULL,
            last_used_at TEXT COLLATE "C" NOT NULL,
            expires_at TEXT COLLATE "C" NOT NULL
        )
        """,
        "CREATE INDEX sessions_by_user ON sessions (user_id)",
    ]

    /// S20c's: the keys the server keeps, sealed, as app.db's migration 5 keeps them.
    static let five = [
        """
        CREATE TABLE secrets (
            user_id TEXT COLLATE "C" REFERENCES users (user_id) ON DELETE CASCADE,
            name TEXT COLLATE "C" NOT NULL,
            key_id TEXT COLLATE "C" NOT NULL,
            sealed BYTEA NOT NULL,
            updated_at TEXT COLLATE "C" NOT NULL
        )
        """,
        "CREATE UNIQUE INDEX secrets_of_user ON secrets (user_id, name) WHERE user_id IS NOT NULL",
        "CREATE UNIQUE INDEX secrets_of_instance ON secrets (name) WHERE user_id IS NULL",
    ]

    /// S20d's: the server's jobs, as app.db's migration 6 keeps them.
    static let six = [
        """
        CREATE TABLE jobs (
            job_id TEXT COLLATE "C" PRIMARY KEY,
            kind TEXT COLLATE "C" NOT NULL,
            subject TEXT COLLATE "C",
            state TEXT COLLATE "C" NOT NULL CHECK (state IN ('queued', 'running', 'succeeded', 'failed', 'cancelled')),
            progress TEXT COLLATE "C",
            fraction DOUBLE PRECISION,
            requested_by TEXT COLLATE "C",
            queued_at TEXT COLLATE "C" NOT NULL,
            started_at TEXT COLLATE "C",
            finished_at TEXT COLLATE "C",
            error TEXT COLLATE "C",
            cancel_requested_by TEXT COLLATE "C",
            cancel_requested_at TEXT COLLATE "C"
        )
        """,
        "CREATE INDEX jobs_by_state ON jobs (state, finished_at)",
    ]

    /// S21c's: the library a Standalone server downloads, as app.db's migration 7 keeps it.
    static let seven = [
        """
        CREATE TABLE library_volumes (
            volume_id TEXT COLLATE "C" PRIMARY KEY,
            state TEXT COLLATE "C" NOT NULL CHECK (state IN ('queued', 'downloading', 'downloaded', 'failed')),
            blob_sha TEXT COLLATE "C",
            size_bytes BIGINT,
            modified_at TEXT COLLATE "C",
            downloaded_at TEXT COLLATE "C",
            sideloaded BIGINT NOT NULL DEFAULT 0,
            figures_stored BIGINT,
            figures_refused BIGINT,
            error TEXT COLLATE "C",
            requested_by TEXT COLLATE "C",
            queued_at TEXT COLLATE "C",
            updated_at TEXT COLLATE "C" NOT NULL
        )
        """,
        "CREATE INDEX library_volumes_by_state ON library_volumes (state, queued_at)",
    ]

    /// S21g's: app.db's eight, the log of the corrections made on this server, with `rowid`, the order the store
    /// took its entries in, which app.db's SQLite keeps for every table.
    static let eight = [
        """
        CREATE TABLE correction_log (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            entry_id TEXT COLLATE "C" PRIMARY KEY,
            correction TEXT COLLATE "C" NOT NULL CHECK (correction IN ('classification', 'person')),
            action TEXT COLLATE "C" NOT NULL CHECK (action IN ('made', 'undone')),
            override_id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C",
            document_id TEXT COLLATE "C",
            is_editorial_note BIGINT,
            parsed_is_editorial_note BIGINT,
            kind TEXT COLLATE "C" CHECK (kind IN ('merge', 'split')),
            volume_id_a TEXT COLLATE "C",
            ref_a TEXT COLLATE "C",
            volume_id_b TEXT COLLATE "C",
            ref_b TEXT COLLATE "C",
            user_id TEXT COLLATE "C" NOT NULL,
            made_at TEXT COLLATE "C" NOT NULL,
            applied_at TEXT COLLATE "C"
        )
        """,
        "CREATE INDEX correction_log_by_document ON correction_log (volume_id, document_id)",
        "CREATE INDEX correction_log_by_override ON correction_log (override_id)",
    ]

    /// S26d's: app.db's nine, each user's verdicts on Related Documents' semantic matches, with `rowid`, the order the
    /// store took them in, which is the log's order, as app.db's SQLite keeps it for every table.
    static let nine = [
        """
        CREATE TABLE semantic_feedback (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            anchor TEXT COLLATE "C" NOT NULL,
            neighbour TEXT COLLATE "C" NOT NULL,
            verdict TEXT COLLATE "C" NOT NULL CHECK (verdict IN ('helpful', 'notHelpful')),
            cosine DOUBLE PRECISION,
            era TEXT COLLATE "C",
            same_volume BIGINT,
            provenance_digest TEXT COLLATE "C",
            recorded_at TEXT COLLATE "C" NOT NULL,
            PRIMARY KEY (user_id, anchor, neighbour)
        )
        """,
    ]

    /// S32b's: app.db's ten, format 8's nine columns, each where its model declares it, and the 24th model type's
    /// table, `collection_templates`. PostgreSQL too adds a column only at a table's end, so the three tables are made
    /// again as app.db's are, their rows copied with their `rowid`, which the identity then goes on from, and each new
    /// table's key, foreign key and sequence take the names the old one's had, as do its NOT NULL constraints, which
    /// PostgreSQL names from 18 on (`renamingConstraints(of:)`).
    static let ten = [
        """
        CREATE TABLE collections_10 (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            note TEXT COLLATE "C",
            subtitle TEXT COLLATE "C",
            author_line TEXT COLLATE "C",
            introduction_text TEXT COLLATE "C",
            introduction_rich_text BYTEA,
            include_colophon BIGINT NOT NULL,
            include_project_provenance BIGINT NOT NULL,
            include_method_appendix BIGINT NOT NULL,
            project_ids TEXT COLLATE "C" NOT NULL,
            saved_search_id TEXT COLLATE "C",
            default_body_depth TEXT COLLATE "C" NOT NULL,
            footnote_style TEXT COLLATE "C" NOT NULL,
            include_footnotes BIGINT,
            include_source_note BIGINT,
            toc_style TEXT COLLATE "C" NOT NULL,
            apply_highlights BIGINT NOT NULL,
            include_notes BIGINT NOT NULL,
            include_word_cloud BIGINT NOT NULL,
            default_include_headnote BIGINT NOT NULL,
            summary_prompt_id TEXT COLLATE "C",
            citation_style TEXT COLLATE "C",
            opening TEXT COLLATE "C",
            labels_json TEXT COLLATE "C",
            default_include_related_documents BIGINT NOT NULL,
            document_break TEXT COLLATE "C",
            page_numbers_in_word BIGINT NOT NULL,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        INSERT INTO collections_10 (
            rowid, user_id, id, name, note, subtitle, author_line, introduction_text, introduction_rich_text,
            include_colophon, include_project_provenance, include_method_appendix, project_ids,
            saved_search_id, default_body_depth, footnote_style, include_footnotes, include_source_note,
            toc_style, apply_highlights, include_notes, include_word_cloud, default_include_headnote,
            summary_prompt_id, citation_style, opening, labels_json, default_include_related_documents,
            document_break, page_numbers_in_word, created_at, last_modified
        ) OVERRIDING SYSTEM VALUE
        SELECT
            rowid, user_id, id, name, note, subtitle, author_line, introduction_text, introduction_rich_text,
            include_colophon, include_project_provenance, include_method_appendix, project_ids,
            saved_search_id, default_body_depth, footnote_style, include_footnotes, include_source_note,
            toc_style, apply_highlights, include_notes, include_word_cloud, default_include_headnote,
            summary_prompt_id, NULL, NULL, NULL, 0, NULL, 0, created_at, last_modified
        FROM collections
        """,
        "DROP TABLE collections",
        "ALTER TABLE collections_10 RENAME TO collections",
        "ALTER INDEX collections_10_pkey RENAME TO collections_pkey",
        "ALTER TABLE collections RENAME CONSTRAINT collections_10_user_id_fkey TO collections_user_id_fkey",
        "ALTER SEQUENCE collections_10_rowid_seq RENAME TO collections_rowid_seq",
        renamingConstraints(of: "collections"),
        "SELECT setval(pg_get_serial_sequence('collections', 'rowid'), coalesce(max(rowid), 0) + 1, false) FROM collections",
        """
        CREATE TABLE collection_entries_10 (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            collection_id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            title_override TEXT COLLATE "C",
            date_line TEXT COLLATE "C",
            sort_order BIGINT NOT NULL,
            level BIGINT NOT NULL,
            research_note_id TEXT COLLATE "C",
            selected_note_ids TEXT COLLATE "C" NOT NULL,
            body_depth_override TEXT COLLATE "C",
            apply_highlights_override BIGINT,
            include_notes_override BIGINT,
            include_source_note_override BIGINT,
            include_footnotes_override BIGINT,
            summary_prompt_id_override TEXT COLLATE "C",
            selected_highlight_ids TEXT COLLATE "C" NOT NULL,
            include_related_documents BIGINT,
            include_headnote BIGINT,
            headnote_summary_id TEXT COLLATE "C",
            headnote_default BIGINT,
            excerpt_start BIGINT,
            excerpt_end BIGINT,
            excerpt_rendering_version TEXT COLLATE "C",
            excerpt_color_tag TEXT COLLATE "C",
            kind TEXT COLLATE "C" NOT NULL,
            generated_block_type TEXT COLLATE "C",
            text TEXT COLLATE "C",
            rich_text BYTEA,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        INSERT INTO collection_entries_10 (
            rowid, user_id, id, collection_id, document_id, volume_id, title_override, date_line, sort_order,
            level, research_note_id, selected_note_ids, body_depth_override, apply_highlights_override,
            include_notes_override, include_source_note_override, include_footnotes_override,
            summary_prompt_id_override, selected_highlight_ids, include_related_documents, include_headnote,
            headnote_summary_id, headnote_default, excerpt_start, excerpt_end, excerpt_rendering_version,
            excerpt_color_tag, kind, generated_block_type, text, rich_text, created_at, last_modified
        ) OVERRIDING SYSTEM VALUE
        SELECT
            rowid, user_id, id, collection_id, document_id, volume_id, title_override, NULL, sort_order, level,
            research_note_id, selected_note_ids, body_depth_override, apply_highlights_override,
            include_notes_override, include_source_note_override, include_footnotes_override,
            summary_prompt_id_override, selected_highlight_ids, include_related_documents, include_headnote,
            headnote_summary_id, NULL, excerpt_start, excerpt_end, excerpt_rendering_version,
            excerpt_color_tag, kind, generated_block_type, text, rich_text, created_at, last_modified
        FROM collection_entries
        """,
        "DROP TABLE collection_entries",
        "ALTER TABLE collection_entries_10 RENAME TO collection_entries",
        "ALTER INDEX collection_entries_10_pkey RENAME TO collection_entries_pkey",
        "ALTER TABLE collection_entries RENAME CONSTRAINT collection_entries_10_user_id_fkey TO collection_entries_user_id_fkey",
        "ALTER SEQUENCE collection_entries_10_rowid_seq RENAME TO collection_entries_rowid_seq",
        renamingConstraints(of: "collection_entries"),
        "SELECT setval(pg_get_serial_sequence('collection_entries', 'rowid'), coalesce(max(rowid), 0) + 1, false) FROM collection_entries",
        "CREATE INDEX collection_entries_by_collection ON collection_entries (user_id, collection_id, sort_order)",
        """
        CREATE TABLE summaries_10 (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            document_id TEXT COLLATE "C" NOT NULL,
            volume_id TEXT COLLATE "C" NOT NULL,
            prompt_id TEXT COLLATE "C" NOT NULL,
            response_text TEXT COLLATE "C" NOT NULL,
            response_format TEXT COLLATE "C" NOT NULL,
            was_chunked BIGINT NOT NULL,
            authorship TEXT COLLATE "C",
            is_headnote_draft BIGINT NOT NULL,
            writer_name TEXT COLLATE "C",
            source_content_hash TEXT COLLATE "C",
            project_id TEXT COLLATE "C",
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
        """
        INSERT INTO summaries_10 (
            rowid, user_id, id, document_id, volume_id, prompt_id, response_text, response_format, was_chunked,
            authorship, is_headnote_draft, writer_name, source_content_hash, project_id, created_at,
            last_modified
        ) OVERRIDING SYSTEM VALUE
        SELECT
            rowid, user_id, id, document_id, volume_id, prompt_id, response_text, response_format, was_chunked,
            authorship, is_headnote_draft, NULL, source_content_hash, project_id, created_at, last_modified
        FROM summaries
        """,
        "DROP TABLE summaries",
        "ALTER TABLE summaries_10 RENAME TO summaries",
        "ALTER INDEX summaries_10_pkey RENAME TO summaries_pkey",
        "ALTER TABLE summaries RENAME CONSTRAINT summaries_10_user_id_fkey TO summaries_user_id_fkey",
        "ALTER SEQUENCE summaries_10_rowid_seq RENAME TO summaries_rowid_seq",
        renamingConstraints(of: "summaries"),
        "SELECT setval(pg_get_serial_sequence('summaries', 'rowid'), coalesce(max(rowid), 0) + 1, false) FROM summaries",
        "CREATE INDEX summaries_by_document ON summaries (user_id, volume_id, document_id)",
        """
        CREATE TABLE collection_templates (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            name TEXT COLLATE "C" NOT NULL,
            opening TEXT COLLATE "C" NOT NULL,
            body_depth TEXT COLLATE "C" NOT NULL,
            include_footnotes BIGINT NOT NULL,
            include_source_note BIGINT NOT NULL,
            include_notes BIGINT NOT NULL,
            apply_highlights BIGINT NOT NULL,
            include_headnotes BIGINT NOT NULL,
            created_at TEXT COLLATE "C",
            last_modified TEXT COLLATE "C",
            PRIMARY KEY (user_id, id)
        )
        """,
    ]

    /// S35b's: app.db's eleven, each user's sends to Zotero that stopped part-way, with `rowid`, as app.db's SQLite keeps
    /// it for every table.
    static let eleven = [
        """
        CREATE TABLE zotero_sends (
            rowid BIGINT GENERATED ALWAYS AS IDENTITY,
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            subject TEXT COLLATE "C" NOT NULL,
            zotero_user_id BIGINT NOT NULL,
            progress TEXT COLLATE "C" NOT NULL,
            reason TEXT COLLATE "C",
            recorded_item_count BIGINT NOT NULL,
            key_updated_at TEXT COLLATE "C" NOT NULL,
            expires_at TEXT COLLATE "C" NOT NULL,
            PRIMARY KEY (user_id, subject, zotero_user_id)
        )
        """,
        "CREATE INDEX zotero_sends_by_expiry ON zotero_sends (expires_at)",
    ]

    /// S38b's: app.db's twelve, teams: a user's kind, the members and what each keeps in a team for themselves, and the
    /// space a stopped send to Zotero sent from. PostgreSQL adds a column at a table's end, as app.db's rebuild puts
    /// `space_id`, and changes `zotero_sends`' key in place, its constraints taking the names a new table's would.
    static let twelve = [
        #"ALTER TABLE users ADD COLUMN kind TEXT COLLATE "C" NOT NULL DEFAULT 'person' CHECK (kind IN ('person', 'team', 'shelf'))"#,
        """
        CREATE TABLE members (
            space_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            member_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            role TEXT COLLATE "C" NOT NULL CHECK (role IN ('viewer', 'editor', 'manager')),
            active_project_id TEXT COLLATE "C",
            added_at TEXT COLLATE "C" NOT NULL,
            PRIMARY KEY (space_id, member_id)
        )
        """,
        "CREATE INDEX members_by_member ON members (member_id)",
        """
        CREATE TABLE member_search_runs (
            space_id TEXT COLLATE "C" NOT NULL,
            member_id TEXT COLLATE "C" NOT NULL,
            search_id TEXT COLLATE "C" NOT NULL,
            freshness_data TEXT COLLATE "C" NOT NULL,
            PRIMARY KEY (space_id, member_id, search_id),
            FOREIGN KEY (space_id, member_id) REFERENCES members (space_id, member_id) ON DELETE CASCADE
        )
        """,
        #"ALTER TABLE zotero_sends ADD COLUMN space_id TEXT COLLATE "C" REFERENCES users (user_id) ON DELETE CASCADE"#,
        "UPDATE zotero_sends SET space_id = user_id",
        "ALTER TABLE zotero_sends ALTER COLUMN space_id SET NOT NULL",
        "ALTER TABLE zotero_sends DROP CONSTRAINT zotero_sends_pkey",
        "ALTER TABLE zotero_sends ADD PRIMARY KEY (user_id, space_id, subject, zotero_user_id)",
    ]

    /// S38d's: app.db's thirteen, each record's version and authorship.
    static let thirteen = [
        """
        CREATE TABLE record_versions (
            space_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            kind TEXT COLLATE "C" NOT NULL,
            record_id TEXT COLLATE "C" NOT NULL,
            version BIGINT NOT NULL,
            made_by TEXT COLLATE "C",
            made_at TEXT COLLATE "C",
            changed_by TEXT COLLATE "C",
            changed_at TEXT COLLATE "C",
            PRIMARY KEY (space_id, kind, record_id)
        )
        """,
    ]

    /// S39b's: app.db's fourteen, what waits in each person's inbox.
    static let fourteen = [
        """
        CREATE TABLE inbox (
            user_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT COLLATE "C" NOT NULL,
            space_id TEXT COLLATE "C" NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            kind TEXT COLLATE "C" NOT NULL,
            record_kind TEXT COLLATE "C",
            record_id TEXT COLLATE "C",
            about TEXT COLLATE "C" NOT NULL,
            payload TEXT COLLATE "C",
            made_by TEXT COLLATE "C",
            made_at TEXT COLLATE "C" NOT NULL,
            PRIMARY KEY (user_id, id)
        )
        """,
        "CREATE INDEX inbox_by_space ON inbox (space_id)",
    ]

    /// Gives each constraint of `table` still named for the rebuild's table, `<table>_10_…`, the name it would have
    /// had on the table itself: from PostgreSQL 18 on, the NOT NULL constraints, which a table's rename leaves as they
    /// were named. Before 18, PostgreSQL names none, and this renames nothing.
    static func renamingConstraints(of table: String) -> String {
        """
        DO $$
        DECLARE kept record;
        BEGIN
            FOR kept IN SELECT conname FROM pg_constraint
                        WHERE conrelid = '\(table)'::regclass AND starts_with(conname, '\(table)_10_') LOOP
                EXECUTE format('ALTER TABLE \(table) RENAME CONSTRAINT %I TO %I', kept.conname,
                               '\(table)_' || substr(kept.conname, \(table.count + 5)));
            END LOOP;
        END
        $$
        """
    }
}
