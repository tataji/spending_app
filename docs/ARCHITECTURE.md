# Architecture and MVP boundaries

## Layers
- domain/: transaction entity, integer minor units, classification, period and deterministic analytics.
- data/: encrypted database, strict CSV/text parser, PDF extraction, Gmail retrieval and demo fixture.
- core/: BLoC Cubit owns state and refreshes data.
- ai/: local Gemma adapter and validated tool supervisor. Question text is provided to Gemma for routing, and the optional categorization suggestion sends a masked merchant descriptor and direction; monetary ledger values remain in Dart.
- features/: mobile dashboard, activity, import approval, insights, budget settings, chat, security and model management.

## Agentic execution
This is a constrained agent workflow, not autonomous multi-agent planning. A separate categorization agent generates an advisory category on user request; the user confirms before saving. Ingestion, extraction, reconciliation, categorization and analytics are deterministic modules; the AI supervisor selects from nine read-only tools (summary, categories, merchant, category, compare, recurring, anomalies, forecast, budget). Strict JSON parser validates tool/period/filter. Invalid inference falls back to deterministic intent routing. No generated SQL, network tools, payments, or account modifications. The final answer template uses computed totals instead of model-generated financial claims.

## Calculation rules
- Positive paise, explicit debit/credit. Income counts credits classified Income. Other credits reported separately. Refunds count separately. Transfers and investment debits excluded from gross expenses. Operating surplus = income + refunds - gross expenses (not bank balance or net worth).
- Recurring payment: three most recent debit amounts for same merchant, 25–35 days apart, each within 10% of latest amount. Candidate only.
- Anomaly: compare expense to previous 90-day expense median, minimum 10 historical records; flag above four times median and ₹5,000. Not fraud determination.
- Forecast: mean of current-month daily run-rate extrapolation and last month's total, at least actual expense; no uncertainty bounds or guarantee.
- Exact duplicate key hashed source/account/record identity. CSV stable row signature + occurrence counter, distinguishing repeated identical rows within one file. Different sources and overlapping exports can differ. Potential duplicates flagged conservatively by amount, direction, near date and account/source; unchecked by default. Review possible duplicates, bank transfers, card bills, reversals and refunds manually. No automatic cross-bank identity matching or balance validation.
- Category corrections may populate a merchant mapping for later unclassified records. Review rule results.

## Threat model
- Financial records not uploaded to remote model or backend. Native Gmail API only receives OAuth credentials/search parameters; model repository receives download request and optional access token. Email subject/body processed locally, no raw email retention in ledger. File picker can create OS temporary files; app requests clearTemporaryFiles after imports.
- SQLCipher encrypted ledger; random key in native secure storage. Code checks cipher_version. Android backup disabled by bootstrap. iOS backup exclusion and screenshot/app-switcher privacy require implementation/verification before production.
- No logging of raw transactions or prompts at app layer. Edge AI logging set to none; dependency diagnostics/native logs should be audited on release builds.
- Biometric/passcode gate on cold launch and manual lock. Not reauthentication for every import or automatic background lock.
- Prompt injection defense: no raw email/statement text enters model; user question bounded and treated as data; only allowlisted tool can execute; no direct AI access to database, credentials, filesystem or network.
- Delete Ledger removes records, budgets, rules and compacts database; does not erase source documents, external backups, Google consent, model files or all OS caches. Remove model and revoke Gmail independently. Secure erasure of flash storage not promised.
- Gmail sender filter not bank-message authenticity verification. Do not rely on this app to decide whether a message is genuine.

## Release checklist
- Resolve/pin dependency lockfile from real Flutter SDK; run analyzer and tests, add integration tests.
- Native smoke tests on minimum-supported and representative Android/iOS devices; model download, SHA import, inference, timeout, memory pressure, interruptions and thermal tests.
- Validate SQLCipher ciphertext, key recovery behavior, backup policy, database deletion, locked screen and logs.
- Test bank CSV/PDF formats, multi-line/table formats, email templates and multi-account reconciliation. Measure parser precision/recall and review rates; never enable unattended import.
- Add OCR/scanned PDF, XLSX, bank-specific parsers and balance reconciliation, incremental Gmail cursor, HTML parsing, attachment processing, asynchronous import, stronger evidence, reports/export and background lock before production.
- Expand Gemma categorization coverage and multi-step workflows with checkpoints, additional agents, test hard prompt cases and latency. No claim of validated LLM accuracy.
- Complete OAuth verification, privacy policy, deletion UX, accessibility testing, license review and security audit. Measure release APK/iOS size; test real financial data only after verification.
