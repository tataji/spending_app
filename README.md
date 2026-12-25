# SpendMind AI
**Flutter • Google Gemma 3 1B • LiteRT-LM • local-first spending analysis**

Version 0.1.0 — MVP source project (not a certified production build).

## What is included
- Material 3 dashboard (light/dark), monthly spending bars, categories, income, refunds, operating surplus, transaction history and search.
- CSV, text PDF (including password prompt), and TXT import, plus manual entry. Conservative extraction and editable approval; exact duplicate identity and possible duplicate flags.
- On-demand read-only Gmail integration: one exact authorized sender, recent financial-alert subjects, plain-text notifications, capped at 200 messages. Requires developer OAuth setup.
- SQLCipher encrypted local database; random key in native secure storage; optional device authentication at launch and manual lock; ledger deletion.
- Gemma 3 1B Instruct Q4 as a separately installed .litertlm model, using Flutter Edge AI / LiteRT-LM; no Python backend, server, Gemini or paid cloud LLM.
- Application-level agentic tool routing and optional Gemma category suggestions (human-confirmed). Gemma picks a validated read-only tool, Dart performs calculations, and a template renders verified data. Rules work offline without the model.
- Category budgets, monthly comparisons, recurring-payment candidates, threshold-based unusual-spending alerts, simple month-end estimate.
- Separate synthetic demo view, sample CSV/TXT, Dart unit tests and setup script.

## Quick start
1. Install Flutter stable **3.50 or later** (Dart 3.14+), Android Studio / SDK, Java as required by Flutter, and Python 3.
2. Unzip the project. In a terminal at the folder containing pubspec.yaml:

    flutter doctor -v
    python tool/bootstrap.py
    flutter pub get
    flutter analyze
    flutter test
    flutter devices
    flutter run

On Windows, use "py -3 tool/bootstrap.py" if "python" is unavailable. The setup script creates missing Android/iOS wrappers using your SDK, configures platform permissions and preserves Dart source. It intentionally does not bundle generated Flutter project wrappers, binary dependencies, a model, an APK or signing keys.

Use a **physical ARM64 Android 11+** phone (USB debugging enabled) for local LiteRT-LM. iOS needs macOS/Xcode, an ARM64 device, iOS 15+, compatible CocoaPods or SwiftPM configuration, and signing. See [platform setup](docs/SETUP.md).

First launch: select **Try sample data** or Settings → Demo mode. Switch demo mode off before adding real records. Demo rows and real rows are filtered separately.

## Run with Gemma
Go to Settings → Download Gemma. Accept the model license at https://huggingface.co/litert-community/Gemma3-1B-IT, create a read token and enter it in the in-app dialog. This uses a pinned URL, not a remote inference service. Alternatively, download the trusted .litertlm model yourself and import its file using a known SHA-256 digest. Don't hard-code credentials.
Use Settings → Test inference. Successful text generation shows the native model can load on that phone. Then open Assistant and ask "How much did I spend on food last month?". The trace displays whether Gemma or fallback selected the tool.

## Import
- **CSV**: preferred schema Date,Description,Debit,Credit,Reference. Alternative: Date,Description,Amount,Direction (positive INR amount, direction DR/CR). See sample_data. Supports ISO and common four-digit-year Indian dates.
- **PDF/TXT**: each recognized line must use date, description, INR amount, explicit DR/CR (or DEBIT/CREDIT), e.g. 2026-12-04 Swiggy 450.50 DR. The parser does not infer arbitrary PDF table layouts or running balances. Scans and Excel files are not implemented. Use a bank CSV export if a PDF does not match.
- **Gmail**: setup OAuth as described in docs/SETUP.md. The user supplies an exact known bank sender. Unsupported/HTML-only emails, multiple amounts and failed/OTP notifications are skipped. Email dates are received date until reviewed.
- Confirm all amounts, directions, dates, categories and possible duplicates. Transfers or card-bill payments should be categorized Transfer if underlying expenses already exist. Mark investments and refunds appropriately; reconciliation is manual for these cases.

## Architecture

    Bank CSV/PDF/TXT or Gmail (read-only)
      --> ingestion / parser
      --> review + conservative duplicate detection
      --> encrypted SQLite ledger (integer paise)
      --> analytics / budgets / recurring / anomaly / forecast
      --> dashboard
    Flutter chat --> Gemma intent agent [local LiteRT-LM]
      --> schema validation + finite tool allowlist
      --> Dart financial tool --> deterministic answer and execution trace

## Validation status
Source and setup script were authored and statically reviewed in a workspace without Flutter/Dart, a physical device, OAuth credentials or Gemma weights. No Flutter dependency resolution, analyze, Dart tests, native compilation, end-to-end Gmail sign-in, on-device Gemma inference, or APK size benchmark has been run here. Run the above commands on your development machine before using real financial records. Unit tests are supplied for calculations, extraction, dedup identities, tool schema and fallback. This is an MVP, not a completed production-grade multi-agent platform.

App size is not measured. Plan for a separate model download of roughly hundreds of MB to 1 GB plus runtime, database and temporary working storage; reserve extra disk/RAM and measure release builds on target devices.

## Detailed documentation
- [Platform, model and OAuth configuration](docs/SETUP.md)
- [Architecture, security and release checklist](docs/ARCHITECTURE.md)
