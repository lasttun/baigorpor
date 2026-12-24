/// prepkit: shared engine, content schema and UI kit for exam-prep apps.
///
/// Layers:
///  * content – schema v1 models, loader and validator
///  * engine  – sessions, multi-gate scoring, learner model (mastery, readiness, mistakes, SRS)
///  * theme   – brand tokens (Design System tokens.json) -> Material theme
///  * ui      – token-driven widgets every app composes into its own screens
library;

export 'src/content/bundle.dart';
export 'src/content/models.dart';
export 'src/engine/cards.dart';
export 'src/engine/progress.dart';
export 'src/engine/session.dart';
export 'src/theme/tokens.dart';
export 'src/ui/exhibit_paper.dart';
export 'src/ui/kit.dart';
export 'src/ui/stamp.dart';
export 'src/ui/streak.dart';
