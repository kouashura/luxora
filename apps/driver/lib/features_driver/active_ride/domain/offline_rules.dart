/// Courses engagées : détectées quand le chauffeur passe hors ligne.
const List<String> kOfflineCancelStatuses = [
  'accepted',
  'driver_arriving',
  'arrived',
  'waiting',
  'in_progress',
  'queued',
];

/// Courses libérées (remises en recherche) au passage hors ligne.
/// `in_progress` n'y figure jamais : un client à bord n'est pas abandonné.
const List<String> kOfflineReleaseStatuses = [
  'accepted',
  'driver_arriving',
  'arrived',
  'waiting',
  'queued',
];
