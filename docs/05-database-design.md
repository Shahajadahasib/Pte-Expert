# 05: Database Design (PostgreSQL)

Conventions: UUID v7 primary keys, `created_at timestamptz default now()`, soft-delete
only where retention law allows, and **append-only** for all scoring tables. Large
binaries go in object storage, referenced by `storage_key`. Migrations: Alembic, one
migration per change, each documented in `backend/migrations/README.md`.

## 1. Identity, consent, privacy

```
app_user(id, auth_subject UNIQUE, email_hash, display_name, ui_locale, explanation_locale,
         pronunciation_variety, first_language, target_score, exam_date, status, created_at, deleted_at)
role(id, name UNIQUE)  user_role(user_id, role_id)
consent_record(id, user_id, purpose ENUM(terms, audio_processing, research_use,
               official_score_collection, marketing), version, granted BOOL, granted_at, withdrawn_at, evidence JSONB)
data_request(id, user_id, kind ENUM(export, delete), status, requested_at, completed_at)
```

## 2. Content (question bank)

```
item(id, public_code UNIQUE, task_type ENUM(22 types + personal_intro), topic_id, status
     ENUM(draft, in_review, approved, published, retired), current_version_id, exposure_count,
     created_by, created_at)
item_version(id, item_id, version INT, content JSONB      -- prompt text, options, blanks, segments
             answer_key JSONB, reference_answer JSONB, rubric_id, explanation JSONB,
             difficulty_authored NUMERIC NULL,             -- author guess (never trusted)
             difficulty_estimated NUMERIC NULL,            -- from response data (IRT)
             source ENUM(human, ai_generated, ai_assisted), generation_meta JSONB,
             content_hash, created_by, created_at, UNIQUE(item_id, version))
asset(id, kind ENUM(audio, image), storage_key, mime, duration_ms, width, height, checksum,
      licence_id, transcript TEXT NULL, speaker_meta JSONB, created_at)
item_version_asset(item_version_id, asset_id, role ENUM(prompt_audio, image, model_audio))
licence(id, kind ENUM(original, licensed, cc), holder, terms_url, expires_at, notes)
rubric(id, task_type, version, descriptors JSONB, source_ref TEXT)
review(id, item_version_id, reviewer_id, stage ENUM(quality, answer_key, difficulty, language, final),
       decision ENUM(approve, reject, changes), notes, created_at)
topic(id, name, parent_id)
item_similarity(item_a, item_b, method, score)           -- duplicate detection
item_stats(item_version_id, n_responses, p_value, point_biserial, irt_a, irt_b, flag_defective, computed_at)
```

## 3. Exams & practice

```
test_form(id, name, blueprint_version, kind ENUM(full_mock, section_mock, custom), created_at)
test_form_item(test_form_id, seq, section ENUM(speaking_writing, reading, listening), item_version_id)
exam_attempt(id, user_id, test_form_id, mode ENUM(exam, practice), status
             ENUM(in_progress, submitted, scoring, scored, abandoned), current_seq,
             section_deadlines JSONB, started_at, submitted_at, client_meta JSONB)
item_response(id, attempt_id NULL, user_id, item_version_id, seq, response JSONB,  -- selections/text
              audio_asset_id NULL, started_at, ended_at, client_events JSONB,
              idempotency_key UNIQUE, created_at)
```

## 4. Scoring & audit (append-only)

```
score_artifact(id, response_id, stage ENUM(audio_qc, asr, alignment, pronunciation, fluency,
               content_llm, grammar, spelling, form, objective), provider, provider_model,
               pipeline_version, request_hash, payload JSONB, storage_key NULL, latency_ms, cost_micros, created_at)
trait_score(id, response_id, trait ENUM(content, form, pronunciation, oral_fluency, grammar,
            vocabulary, spelling, dsc, glr, objective), band NUMERIC, max_band NUMERIC,
            continuous NUMERIC, confidence NUMERIC, rubric_version, pipeline_version, created_at)
item_score(id, response_id, points NUMERIC, max_points NUMERIC, gated BOOL, pipeline_version, created_at)
score_estimate(id, attempt_id, scope ENUM(overall, listening, reading, speaking, writing),
               value NUMERIC, lo NUMERIC, hi NUMERIC, confidence_label, calibration_version,
               model_version, features JSONB, scored_at)
human_rating(id, response_id, rater_id, trait, band, notes, created_at)
calibration_model(version PK, algorithm, params JSONB, train_hash, calib_hash, metrics JSONB,
                  status ENUM(candidate, active, retired), created_at)
official_result(id, user_id, test_date, overall, listening, reading, speaking, writing,
                evidence_storage_key NULL, verified BOOL, consent_id, dataset_split, created_at)
```

## 5. Teacher & notebooks

```
mistake(id, user_id, response_id, category ENUM(pronunciation, grammar, vocabulary, spelling,
        form, content, strategy), key TEXT,             -- e.g. word 'thorough' / rule 'SVA'
        evidence JSONB, severity, created_at)
notebook_entry(id, user_id, kind ENUM(pronunciation, grammar, vocabulary), key, payload JSONB,
               srs_due_at, srs_interval_days, ease, last_reviewed_at, created_at)
practice_session(id, user_id, started_at, ended_at, minutes_active)
recommendation(id, user_id, date, payload JSONB, generated_by_version)
```

## 6. Integrity rules
- Exam-mode response endpoints load `answer_key` only server-side. Answer keys are
  stored in `item_version.answer_key` and never joined into student-facing views.
- `trait_score`, `item_score`, `score_estimate` and `score_artifact` have no UPDATE
  grants for the app role (DB-level enforcement).
- Deletion: a user hard-delete cascades to responses and audio objects (bucket
  lifecycle job). It keeps only aggregated, anonymised item statistics.
