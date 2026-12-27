// The user store's numbered, forward-only migrations.

/// The SQL of each migration of `app.db`. Each entry is one migration; its number is its position,
/// starting at 1. Never edit one that has shipped: add another, and with it any change to
/// `UserStoreSchema`.
public enum UserStoreMigrations {
    public static let all: [String] = [one, two, three, four, five, six, seven, eight, nine, ten, eleven, twelve, thirteen, fourteen]

    /// S2: the single user, and corrections as override rows.
    static let one = """
        CREATE TABLE users (
            user_id TEXT PRIMARY KEY,
            display_name TEXT NOT NULL,
            created_at TEXT NOT NULL
        );
        INSERT INTO users (user_id, display_name, created_at)
            VALUES ('owner', 'Owner', strftime('%Y-%m-%dT%H:%M:%SZ', 'now'));
        CREATE TABLE index_corrections (
            volume_id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            field TEXT NOT NULL,
            value TEXT NOT NULL,
            recorded_by TEXT NOT NULL REFERENCES users (user_id),
            recorded_at TEXT NOT NULL,
            PRIMARY KEY (volume_id, document_id, field)
        );
        """

    /// S14a: a table for each of the 23 model types in the app's `frusModelTypes` at `2767a128`,
    /// as `UserStoreSchema` describes them; the indexes their screens will read them by; and
    /// `user_search`, whose rows a trigger deletes with their user. The two override tables replace `index_corrections`, whose rows become
    /// classification overrides: a correction of the flag asserts the value the TEI did not give.
    static let two = """
        CREATE TABLE notes (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            body_text TEXT NOT NULL,
            rich_text BLOB,
            project_ids TEXT NOT NULL,
            user_tag_ids TEXT NOT NULL,
            selected_summary_ids TEXT NOT NULL,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE highlights (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            start_offset INTEGER NOT NULL,
            end_offset INTEGER NOT NULL,
            color_tag TEXT NOT NULL,
            note_id TEXT,
            selected_text TEXT NOT NULL,
            rendering_version TEXT NOT NULL,
            created_at TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE tags (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE tag_assignments (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            tag_id TEXT NOT NULL,
            created_at TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE collections (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            note TEXT,
            subtitle TEXT,
            author_line TEXT,
            introduction_text TEXT,
            introduction_rich_text BLOB,
            include_colophon INTEGER NOT NULL,
            include_project_provenance INTEGER NOT NULL,
            include_method_appendix INTEGER NOT NULL,
            project_ids TEXT NOT NULL,
            saved_search_id TEXT,
            default_body_depth TEXT NOT NULL,
            footnote_style TEXT NOT NULL,
            include_footnotes INTEGER,
            include_source_note INTEGER,
            toc_style TEXT NOT NULL,
            apply_highlights INTEGER NOT NULL,
            include_notes INTEGER NOT NULL,
            include_word_cloud INTEGER NOT NULL,
            default_include_headnote INTEGER NOT NULL,
            summary_prompt_id TEXT,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE collection_entries (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            collection_id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            title_override TEXT,
            sort_order INTEGER NOT NULL,
            level INTEGER NOT NULL,
            research_note_id TEXT,
            selected_note_ids TEXT NOT NULL,
            body_depth_override TEXT,
            apply_highlights_override INTEGER,
            include_notes_override INTEGER,
            include_source_note_override INTEGER,
            include_footnotes_override INTEGER,
            summary_prompt_id_override TEXT,
            selected_highlight_ids TEXT NOT NULL,
            include_related_documents INTEGER,
            include_headnote INTEGER,
            headnote_summary_id TEXT,
            excerpt_start INTEGER,
            excerpt_end INTEGER,
            excerpt_rendering_version TEXT,
            excerpt_color_tag TEXT,
            kind TEXT NOT NULL,
            generated_block_type TEXT,
            text TEXT,
            rich_text BLOB,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE projects (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            research_question TEXT,
            default_date_range_start TEXT,
            default_date_range_end TEXT,
            default_subject_tag_ids TEXT NOT NULL,
            default_country_tag_ids TEXT NOT NULL,
            lead_axis_weights TEXT,
            default_user_tag_ids TEXT NOT NULL,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE project_leads (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            project_id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            aggregate_score REAL NOT NULL,
            contributing_seed_keys TEXT NOT NULL,
            header TEXT NOT NULL,
            document_number TEXT,
            is_editorial_note INTEGER NOT NULL,
            first_surfaced_at TEXT NOT NULL,
            last_computed_at TEXT NOT NULL,
            dismissed INTEGER NOT NULL,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE saved_searches (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            query_text TEXT NOT NULL,
            phrase_text TEXT NOT NULL,
            prefix_wildcard TEXT NOT NULL,
            boolean_mode_raw TEXT NOT NULL,
            excluded_terms_csv TEXT NOT NULL,
            scope_flags INTEGER NOT NULL,
            date_range_start TEXT,
            date_range_end TEXT,
            subject_tag_ids_csv TEXT NOT NULL,
            document_type_filter_raw TEXT NOT NULL,
            person_ref TEXT NOT NULL,
            sort_order TEXT NOT NULL,
            created_at TEXT,
            last_modified TEXT,
            parameters_data TEXT,
            freshness_data TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE working_corpora (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            document_keys TEXT NOT NULL,
            captured_at TEXT,
            source_query TEXT,
            source_description TEXT,
            indexed_volume_count_at_capture INTEGER,
            was_truncated_at_capture INTEGER,
            total_match_count_at_capture INTEGER,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE volume_scopes (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            volume_ids TEXT NOT NULL,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE trail_reading (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            display_title TEXT,
            project_id TEXT,
            accessed_at TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE trail_search (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            query_text TEXT NOT NULL,
            result_count INTEGER NOT NULL,
            project_id TEXT,
            executed_at TEXT,
            loaded_count INTEGER,
            match_count INTEGER,
            fetch_limit INTEGER,
            indexed_volume_count INTEGER,
            scope_signature TEXT,
            applied_corpus_id TEXT,
            rendered_expression TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE trail_export (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            format TEXT NOT NULL,
            document_count INTEGER NOT NULL,
            collection_name TEXT,
            project_id TEXT,
            exported_at TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE visit_plans (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            inquiry_text TEXT,
            project_ids TEXT NOT NULL,
            tiers_data TEXT,
            deliverable_toggles_data TEXT,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE visit_documents (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            plan_id TEXT NOT NULL,
            document_key TEXT NOT NULL,
            include_source INTEGER NOT NULL,
            include_external_refs INTEGER NOT NULL,
            state_data BLOB,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE visit_targets (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            plan_id TEXT NOT NULL,
            target_key TEXT NOT NULL,
            tier_id TEXT,
            included INTEGER NOT NULL,
            user_note TEXT,
            state_data BLOB,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE summaries (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            prompt_id TEXT NOT NULL,
            response_text TEXT NOT NULL,
            response_format TEXT NOT NULL,
            was_chunked INTEGER NOT NULL,
            authorship TEXT,
            is_headnote_draft INTEGER NOT NULL,
            source_content_hash TEXT,
            project_id TEXT,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE prompts (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            prompt_text TEXT NOT NULL,
            response_format TEXT NOT NULL,
            is_standard INTEGER NOT NULL,
            schema TEXT,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE annotation_reviews (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            annotation_type TEXT NOT NULL,
            annotation_id TEXT,
            volume_id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            content_hash TEXT NOT NULL,
            change_kind TEXT,
            reviewed_at TEXT,
            PRIMARY KEY (user_id, id)
        );
        CREATE TABLE preferences (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            wc_min_length INTEGER NOT NULL,
            wc_min_count INTEGER NOT NULL,
            wc_fold_plurals INTEGER NOT NULL,
            wc_filter_markings INTEGER NOT NULL,
            wc_exclude_boilerplate INTEGER NOT NULL,
            wc_global_stopwords_json TEXT NOT NULL,
            wc_lens_stopwords_json TEXT NOT NULL,
            citation_style_raw TEXT NOT NULL,
            default_document_mode_raw TEXT NOT NULL,
            research_logging_enabled INTEGER NOT NULL,
            list_order_json TEXT NOT NULL,
            PRIMARY KEY (user_id)
        );
        CREATE TABLE person_overrides (
            id TEXT NOT NULL,
            kind TEXT NOT NULL,
            volume_id_a TEXT NOT NULL,
            ref_a TEXT NOT NULL,
            volume_id_b TEXT,
            ref_b TEXT,
            created_at TEXT,
            PRIMARY KEY (id)
        );
        CREATE TABLE classification_overrides (
            id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            is_editorial_note INTEGER NOT NULL,
            parsed_is_editorial_note INTEGER NOT NULL,
            created_at TEXT,
            PRIMARY KEY (id)
        );

        CREATE INDEX notes_by_document ON notes (user_id, volume_id, document_id);
        CREATE INDEX highlights_by_document ON highlights (user_id, volume_id, document_id);
        CREATE INDEX tag_assignments_by_document ON tag_assignments (user_id, volume_id, document_id);
        CREATE INDEX tag_assignments_by_tag ON tag_assignments (user_id, tag_id);
        CREATE INDEX collection_entries_by_collection ON collection_entries (user_id, collection_id, sort_order);
        CREATE INDEX project_leads_by_project ON project_leads (user_id, project_id);
        CREATE INDEX trail_reading_by_time ON trail_reading (user_id, accessed_at);
        CREATE INDEX trail_search_by_time ON trail_search (user_id, executed_at);
        CREATE INDEX trail_export_by_time ON trail_export (user_id, exported_at);
        CREATE INDEX visit_documents_by_plan ON visit_documents (user_id, plan_id);
        CREATE INDEX visit_targets_by_plan ON visit_targets (user_id, plan_id);
        CREATE INDEX summaries_by_document ON summaries (user_id, volume_id, document_id);
        CREATE INDEX annotation_reviews_by_document ON annotation_reviews (user_id, volume_id, document_id);
        CREATE INDEX classification_overrides_by_document ON classification_overrides (volume_id, document_id);

        -- Each user's note and summary text for one document, as the Mac's user_content holds a
        -- document's: the same two indexed columns and the corpus's tokenizer.
        CREATE VIRTUAL TABLE user_search USING fts5(
            user_id UNINDEXED,
            document_id UNINDEXED,
            volume_id UNINDEXED,
            summary_text,
            note_text,
            tokenize = 'porter unicode61'
        );
        -- A virtual table cannot refer to users, so its rows go with their user by a trigger.
        CREATE TRIGGER user_search_follows_users AFTER DELETE ON users
        BEGIN
            DELETE FROM user_search WHERE user_id = old.user_id;
        END;

        INSERT INTO classification_overrides
            (id, volume_id, document_id, is_editorial_note, parsed_is_editorial_note, created_at)
        SELECT
            hex(randomblob(4)) || '-' || hex(randomblob(2)) || '-4' || substr(hex(randomblob(2)), 2) || '-'
                || substr('89AB', 1 + (random() & 3), 1) || substr(hex(randomblob(2)), 2) || '-'
                || hex(randomblob(6)),
            volume_id,
            document_id,
            value IN ('1', 'true'),
            value NOT IN ('1', 'true'),
            strftime('%Y-%m-%dT%H:%M:%fZ', recorded_at)
        FROM index_corrections
        WHERE field = 'is_editorial_note'
        ORDER BY recorded_at, rowid;
        DROP TABLE index_corrections;
        """

    /// S17f's: the project each user works in, the web's own, since the Mac keeps its active project
    /// on each device (`AppState.activeProjectId`) and a user here has one, which a trail row's
    /// `project_id` is stamped from as the Mac stamps it. NULL is the Mac's Global Context.
    static let three = """
        ALTER TABLE users ADD COLUMN active_project_id TEXT;
        """

    /// S20b's: local accounts, `FRUS_AUTH=local`. A user gains the Argon2id hash of their password, as
    /// its PHC string, none for one who cannot sign in; a role, each of reader, curator and admin the
    /// one before it and more, a reader's unless the user is `owner`, who holds the three under
    /// `FRUS_AUTH=none` and so is an admin; when the account was disabled; and its last sign-in. A
    /// session is keyed by the SHA-256 of the token its cookie carries, so that neither the store nor a
    /// backup of it holds a token that signs anyone in, and goes with its user.
    static let four = """
        ALTER TABLE users ADD COLUMN password_hash TEXT;
        ALTER TABLE users ADD COLUMN role TEXT NOT NULL DEFAULT 'reader' CHECK (role IN ('reader', 'curator', 'admin'));
        ALTER TABLE users ADD COLUMN disabled_at TEXT;
        ALTER TABLE users ADD COLUMN last_sign_in_at TEXT;
        UPDATE users SET role = 'admin' WHERE user_id = 'owner';
        CREATE TABLE sessions (
            session_id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            created_at TEXT NOT NULL,
            last_used_at TEXT NOT NULL,
            expires_at TEXT NOT NULL
        );
        CREATE INDEX sessions_by_user ON sessions (user_id);
        """

    /// S20c's: the keys the server keeps for the outside services it calls, a user's own, by their id, or
    /// the instance's, with no user, each by its name, of which a user or the instance has one. A row
    /// holds no key as it was given: `sealed` is the key under AES-GCM, with what it takes to open it
    /// but the key file (`SecretKey`), and `key_id` names the key file it was sealed under, so that a
    /// server can tell a store whose keys its key file does not open. A user's keys go with the user.
    static let five = """
        CREATE TABLE secrets (
            user_id TEXT REFERENCES users (user_id) ON DELETE CASCADE,
            name TEXT NOT NULL,
            key_id TEXT NOT NULL,
            sealed BLOB NOT NULL,
            updated_at TEXT NOT NULL
        );
        CREATE UNIQUE INDEX secrets_of_user ON secrets (user_id, name) WHERE user_id IS NOT NULL;
        CREATE UNIQUE INDEX secrets_of_instance ON secrets (name) WHERE user_id IS NULL;
        """

    /// S20d's: the server's jobs, which its queue runs one at a time, each a row kept as it goes, so
    /// that the admin's Jobs list outlives a restart: what it does (`kind`, such as `indexImport`), what
    /// it works on, its state, a line of its progress and how far through it is where it can tell, who
    /// asked (NULL for the server itself, as an export found in /data/import), when it was queued,
    /// started and finished, why it failed, and who asked it to stop, and when. A job a server stopped
    /// mid-way is marked failed at the next start. The rows hold no research and no key: a user's id,
    /// an export's file name and the server's own sentences.
    static let six = """
        CREATE TABLE jobs (
            job_id TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            subject TEXT,
            state TEXT NOT NULL CHECK (state IN ('queued', 'running', 'succeeded', 'failed', 'cancelled')),
            progress TEXT,
            fraction REAL,
            requested_by TEXT,
            queued_at TEXT NOT NULL,
            started_at TEXT,
            finished_at TEXT,
            error TEXT,
            cancel_requested_by TEXT,
            cancel_requested_at TEXT
        );
        CREATE INDEX jobs_by_state ON jobs (state, finished_at);
        """

    /// S21c's: the library a Standalone server downloads, one row a catalogue volume it has been asked
    /// for. `state` is its download's: `queued` while a job waits to fetch it, `downloading` while one
    /// does, then `downloaded` or `failed`, with why in the server's own sentence; a row left `queued`
    /// or `downloading` by a server that stopped is fetched again at the next start, volume by volume.
    /// `blob_sha` and `size_bytes` describe the file in the volumes folder, the git blob SHA-1 GitHub's
    /// listing gives and its length, checked before it took its place, with its modification time then, which
    /// with its length says that the file is still the one hashed, when it was downloaded and
    /// whether it was side-loaded (S21e), and the figure images fetched beside it and refused by the
    /// host. A volume never asked for has no row. No row holds research or a key: a volume's id, the
    /// server's sentences, and who asked.
    static let seven = """
        CREATE TABLE library_volumes (
            volume_id TEXT PRIMARY KEY,
            state TEXT NOT NULL CHECK (state IN ('queued', 'downloading', 'downloaded', 'failed')),
            blob_sha TEXT,
            size_bytes INTEGER,
            modified_at TEXT,
            downloaded_at TEXT,
            sideloaded INTEGER NOT NULL DEFAULT 0,
            figures_stored INTEGER,
            figures_refused INTEGER,
            error TEXT,
            requested_by TEXT,
            queued_at TEXT,
            updated_at TEXT NOT NULL
        );
        CREATE INDEX library_volumes_by_state ON library_volumes (state, queued_at);
        """

    /// S21g's: the log of the corrections made on this server, a curator's (SPEC, Tenancy and roles), the audit
    /// SPEC's risk of shared corrections asks for. Each entry is one correction made or undone: a document's
    /// classification, editorial note or document, as `classification_overrides` holds it, with what the TEI said;
    /// or a person-identity correction, a merge or a separation, as `person_overrides` holds it, by the members it
    /// anchors on; the override row it made or removed (`override_id`); who, by their id, and when; and when the
    /// index took it (`applied_at`), NULL while it waits, for a Standalone server's job or an Import server's next
    /// export. An undone classification records the value it restored, FRUS's own. No entry is research: no export
    /// carries one, and erasing a user's research leaves the entries that name them, the instance's record.
    static let eight = """
        CREATE TABLE correction_log (
            entry_id TEXT PRIMARY KEY,
            correction TEXT NOT NULL CHECK (correction IN ('classification', 'person')),
            action TEXT NOT NULL CHECK (action IN ('made', 'undone')),
            override_id TEXT NOT NULL,
            volume_id TEXT,
            document_id TEXT,
            is_editorial_note INTEGER,
            parsed_is_editorial_note INTEGER,
            kind TEXT CHECK (kind IN ('merge', 'split')),
            volume_id_a TEXT,
            ref_a TEXT,
            volume_id_b TEXT,
            ref_b TEXT,
            user_id TEXT NOT NULL,
            made_at TEXT NOT NULL,
            applied_at TEXT
        );
        CREATE INDEX correction_log_by_document ON correction_log (volume_id, document_id);
        CREATE INDEX correction_log_by_override ON correction_log (override_id);
        """

    /// S26d's: each user's verdicts on Related Documents' semantic matches, the app's two on a row's menu, which the app
    /// keeps in one file a device (`SemanticFeedbackLog`) and the web for each user, by the owner's answer of 23
    /// November. A row is the app's entry (`SemanticFeedbackEntry`): the pair, each `volumeId/documentId`, the verdict,
    /// the calibrated cosine the row was ranked on, the anchor's era as the app's `CoverageEra` banding writes it,
    /// whether one volume holds both, and the vector generation's provenance digest, with when it was given. A second
    /// verdict on a pair replaces the first, written after every other, so that `rowid` is the log's order, oldest
    /// first, and a user keeps the newest 2,000. A user's verdicts go with the user and with the erasure of their
    /// research; no research export carries them, as the app's carries none: their file is the app's own,
    /// `frus-semantic-feedback.json`.
    static let nine = """
        CREATE TABLE semantic_feedback (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            anchor TEXT NOT NULL,
            neighbour TEXT NOT NULL,
            verdict TEXT NOT NULL CHECK (verdict IN ('helpful', 'notHelpful')),
            cosine REAL,
            era TEXT,
            same_volume INTEGER,
            provenance_digest TEXT,
            recorded_at TEXT NOT NULL,
            PRIMARY KEY (user_id, anchor, neighbour)
        );
        """

    /// S32b's: format 8's, FRUS Explorer 1.1's (FRUS-Explorer#2053, #2092). Nine stored properties, each where its
    /// model declares it, as `UserStoreSchema` keeps every column: a collection's citation style, opening, wording
    /// (`labels_json`), related documents by default, document break and page numbers in Word (L43, L48); an entry's
    /// date line and a heading's headnote default; a headnote draft's writer. SQLite adds a column only at a table's
    /// end, and one that is `NOT NULL` only with a default, which no column of the schema has, so the three tables are
    /// made again beside the old and take their names, as SQLite's own procedure for other schema changes makes them,
    /// with their rows copied in their order and each `rowid` kept. A row the store held takes what the app's model
    /// gives a record from before the property: false for the two `Bool`s, none for the rest. And the 24th model
    /// type's table, `collection_templates`, the templates a reader saves with Save as Template… (L47).
    static let ten = """
        CREATE TABLE collections_10 (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            note TEXT,
            subtitle TEXT,
            author_line TEXT,
            introduction_text TEXT,
            introduction_rich_text BLOB,
            include_colophon INTEGER NOT NULL,
            include_project_provenance INTEGER NOT NULL,
            include_method_appendix INTEGER NOT NULL,
            project_ids TEXT NOT NULL,
            saved_search_id TEXT,
            default_body_depth TEXT NOT NULL,
            footnote_style TEXT NOT NULL,
            include_footnotes INTEGER,
            include_source_note INTEGER,
            toc_style TEXT NOT NULL,
            apply_highlights INTEGER NOT NULL,
            include_notes INTEGER NOT NULL,
            include_word_cloud INTEGER NOT NULL,
            default_include_headnote INTEGER NOT NULL,
            summary_prompt_id TEXT,
            citation_style TEXT,
            opening TEXT,
            labels_json TEXT,
            default_include_related_documents INTEGER NOT NULL,
            document_break TEXT,
            page_numbers_in_word INTEGER NOT NULL,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        INSERT INTO collections_10 (
            rowid, user_id, id, name, note, subtitle, author_line, introduction_text, introduction_rich_text,
            include_colophon, include_project_provenance, include_method_appendix, project_ids,
            saved_search_id, default_body_depth, footnote_style, include_footnotes, include_source_note,
            toc_style, apply_highlights, include_notes, include_word_cloud, default_include_headnote,
            summary_prompt_id, citation_style, opening, labels_json, default_include_related_documents,
            document_break, page_numbers_in_word, created_at, last_modified
        )
        SELECT
            rowid, user_id, id, name, note, subtitle, author_line, introduction_text, introduction_rich_text,
            include_colophon, include_project_provenance, include_method_appendix, project_ids,
            saved_search_id, default_body_depth, footnote_style, include_footnotes, include_source_note,
            toc_style, apply_highlights, include_notes, include_word_cloud, default_include_headnote,
            summary_prompt_id, NULL, NULL, NULL, 0, NULL, 0, created_at, last_modified
        FROM collections;
        DROP TABLE collections;
        ALTER TABLE collections_10 RENAME TO collections;
        CREATE TABLE collection_entries_10 (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            collection_id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            title_override TEXT,
            date_line TEXT,
            sort_order INTEGER NOT NULL,
            level INTEGER NOT NULL,
            research_note_id TEXT,
            selected_note_ids TEXT NOT NULL,
            body_depth_override TEXT,
            apply_highlights_override INTEGER,
            include_notes_override INTEGER,
            include_source_note_override INTEGER,
            include_footnotes_override INTEGER,
            summary_prompt_id_override TEXT,
            selected_highlight_ids TEXT NOT NULL,
            include_related_documents INTEGER,
            include_headnote INTEGER,
            headnote_summary_id TEXT,
            headnote_default INTEGER,
            excerpt_start INTEGER,
            excerpt_end INTEGER,
            excerpt_rendering_version TEXT,
            excerpt_color_tag TEXT,
            kind TEXT NOT NULL,
            generated_block_type TEXT,
            text TEXT,
            rich_text BLOB,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        INSERT INTO collection_entries_10 (
            rowid, user_id, id, collection_id, document_id, volume_id, title_override, date_line, sort_order,
            level, research_note_id, selected_note_ids, body_depth_override, apply_highlights_override,
            include_notes_override, include_source_note_override, include_footnotes_override,
            summary_prompt_id_override, selected_highlight_ids, include_related_documents, include_headnote,
            headnote_summary_id, headnote_default, excerpt_start, excerpt_end, excerpt_rendering_version,
            excerpt_color_tag, kind, generated_block_type, text, rich_text, created_at, last_modified
        )
        SELECT
            rowid, user_id, id, collection_id, document_id, volume_id, title_override, NULL, sort_order, level,
            research_note_id, selected_note_ids, body_depth_override, apply_highlights_override,
            include_notes_override, include_source_note_override, include_footnotes_override,
            summary_prompt_id_override, selected_highlight_ids, include_related_documents, include_headnote,
            headnote_summary_id, NULL, excerpt_start, excerpt_end, excerpt_rendering_version,
            excerpt_color_tag, kind, generated_block_type, text, rich_text, created_at, last_modified
        FROM collection_entries;
        DROP TABLE collection_entries;
        ALTER TABLE collection_entries_10 RENAME TO collection_entries;
        CREATE INDEX collection_entries_by_collection ON collection_entries (user_id, collection_id, sort_order);
        CREATE TABLE summaries_10 (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            document_id TEXT NOT NULL,
            volume_id TEXT NOT NULL,
            prompt_id TEXT NOT NULL,
            response_text TEXT NOT NULL,
            response_format TEXT NOT NULL,
            was_chunked INTEGER NOT NULL,
            authorship TEXT,
            is_headnote_draft INTEGER NOT NULL,
            writer_name TEXT,
            source_content_hash TEXT,
            project_id TEXT,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        INSERT INTO summaries_10 (
            rowid, user_id, id, document_id, volume_id, prompt_id, response_text, response_format, was_chunked,
            authorship, is_headnote_draft, writer_name, source_content_hash, project_id, created_at,
            last_modified
        )
        SELECT
            rowid, user_id, id, document_id, volume_id, prompt_id, response_text, response_format, was_chunked,
            authorship, is_headnote_draft, NULL, source_content_hash, project_id, created_at, last_modified
        FROM summaries;
        DROP TABLE summaries;
        ALTER TABLE summaries_10 RENAME TO summaries;
        CREATE INDEX summaries_by_document ON summaries (user_id, volume_id, document_id);
        CREATE TABLE collection_templates (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            name TEXT NOT NULL,
            opening TEXT NOT NULL,
            body_depth TEXT NOT NULL,
            include_footnotes INTEGER NOT NULL,
            include_source_note INTEGER NOT NULL,
            include_notes INTEGER NOT NULL,
            apply_highlights INTEGER NOT NULL,
            include_headnotes INTEGER NOT NULL,
            created_at TEXT,
            last_modified TEXT,
            PRIMARY KEY (user_id, id)
        );
        """

    /// S35b's: the sends to Zotero that stopped part-way, which a finish resumes (FRUS-Explorer#2056, the app's
    /// `ZoteroSendProgressStore`). The app keeps one file a device for what was sent, a collection or a document, and the
    /// Zotero account it went to; the server keeps one row a user for each, its `subject` `collection:` and the
    /// collection's id or `document:` and the document's `volumeId/documentId`. A row is the app's `StoppedZoteroSend`:
    /// the kit's `ZoteroSendProgress` as the app's file encodes it, the sentence the send stopped with, none while it runs
    /// or when the server ended first, and how many of its documents the export history counts; with the stored Zotero
    /// key's time, so that a row is offered only for the key it was sent with, and when it can no longer be finished, the
    /// progress's `expiresAt`, 12 hours after its write in flight was first sent. No research export carries a row, as the
    /// app's carries none: its files are the device's alone.
    static let eleven = """
        CREATE TABLE zotero_sends (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            subject TEXT NOT NULL,
            zotero_user_id INTEGER NOT NULL,
            progress TEXT NOT NULL,
            reason TEXT,
            recorded_item_count INTEGER NOT NULL,
            key_updated_at TEXT NOT NULL,
            expires_at TEXT NOT NULL,
            PRIMARY KEY (user_id, subject, zotero_user_id)
        );
        CREATE INDEX zotero_sends_by_expiry ON zotero_sends (expires_at);
        """

    /// S38b's: teams (PLAN's phase 6). A user is a person, a team or the shared shelf, its `kind`, and every user made
    /// before is a person. A team's id has a form no person's name may take (`SpaceIDs`), so that no one signs in as one.
    /// A row of `members` is a person in a team, with their role, viewer, editor or manager, and what they keep there for
    /// themselves: the project they work in, as `users.active_project_id` keeps the one they work in in their own space,
    /// and in `member_search_runs` when they last ran each of the team's saved searches and what it found then, the
    /// kit's `SavedSearchFreshness` as a saved search's `freshness_data` holds it, which in a person's own space the
    /// search keeps itself. Each goes with the team and with the person. A stopped send to Zotero gains the space whose
    /// collection or document it sent, `space_id`, since an import keeps each record's id, so that one collection's id
    /// can be in two spaces: every send kept so far was of its sender's own. SQLite changes no table's key, so
    /// `zotero_sends` is made again with the space last, where PostgreSQL adds it, its rows copied with their `rowid`.
    static let twelve = """
        ALTER TABLE users ADD COLUMN kind TEXT NOT NULL DEFAULT 'person' CHECK (kind IN ('person', 'team', 'shelf'));
        CREATE TABLE members (
            space_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            member_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            role TEXT NOT NULL CHECK (role IN ('viewer', 'editor', 'manager')),
            active_project_id TEXT,
            added_at TEXT NOT NULL,
            PRIMARY KEY (space_id, member_id)
        );
        CREATE INDEX members_by_member ON members (member_id);
        CREATE TABLE member_search_runs (
            space_id TEXT NOT NULL,
            member_id TEXT NOT NULL,
            search_id TEXT NOT NULL,
            freshness_data TEXT NOT NULL,
            PRIMARY KEY (space_id, member_id, search_id),
            FOREIGN KEY (space_id, member_id) REFERENCES members (space_id, member_id) ON DELETE CASCADE
        );
        CREATE TABLE zotero_sends_12 (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            subject TEXT NOT NULL,
            zotero_user_id INTEGER NOT NULL,
            progress TEXT NOT NULL,
            reason TEXT,
            recorded_item_count INTEGER NOT NULL,
            key_updated_at TEXT NOT NULL,
            expires_at TEXT NOT NULL,
            space_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            PRIMARY KEY (user_id, space_id, subject, zotero_user_id)
        );
        INSERT INTO zotero_sends_12 (
            rowid, user_id, subject, zotero_user_id, progress, reason, recorded_item_count, key_updated_at, expires_at, space_id
        )
        SELECT rowid, user_id, subject, zotero_user_id, progress, reason, recorded_item_count, key_updated_at, expires_at, user_id
        FROM zotero_sends;
        DROP TABLE zotero_sends;
        ALTER TABLE zotero_sends_12 RENAME TO zotero_sends;
        CREATE INDEX zotero_sends_by_expiry ON zotero_sends (expires_at);
        """

    /// S38d's: versions and authorship. A row of `record_versions` is one record of a space's, a person's or a team's:
    /// its kind (`RecordKind`), its id, a UUID in uppercase or a document's `volumeId/documentId`, its version, which
    /// moves on one with each change, and who made it and changed it last, each a person's id, with when. It goes with
    /// its space. Its authors name people with no key, so that what a member made stays theirs when they leave. A
    /// record made before has no row, and is at version 0.
    static let thirteen = """
        CREATE TABLE record_versions (
            space_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            kind TEXT NOT NULL,
            record_id TEXT NOT NULL,
            version INTEGER NOT NULL,
            made_by TEXT,
            made_at TEXT,
            changed_by TEXT,
            changed_at TEXT,
            PRIMARY KEY (space_id, kind, record_id)
        );
        """

    /// S39b's: the inbox, what waits for a person until they answer it. A row is one thing sent to them, of a `kind`: a
    /// copy of a record that a teammate sent (*Send a Copy to…*), and what a later row sends (S40b's mentions). It names
    /// whose inbox it's in, the space it was taken from, and who sent it, who is named with no key, as a record's authors
    /// are. A copy's `record_kind` and `record_id` say which record of its `payload` it is, which holds the record with
    /// what goes with it as the kit's export writes them, as they were when it was sent; `about` is what the inbox shows
    /// of it, as the API writes it. A row goes when it's answered, with the person whose inbox it's in, and with the
    /// space it was taken from.
    static let fourteen = """
        CREATE TABLE inbox (
            user_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            id TEXT NOT NULL,
            space_id TEXT NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
            kind TEXT NOT NULL,
            record_kind TEXT,
            record_id TEXT,
            about TEXT NOT NULL,
            payload TEXT,
            made_by TEXT,
            made_at TEXT NOT NULL,
            PRIMARY KEY (user_id, id)
        );
        CREATE INDEX inbox_by_space ON inbox (space_id);
        """
}
