const int kDriverMaxWaitMinutes = 10;
const int kNoShowFee = 1000;

/// Motifs lies au chauffeur : la course est reproposee a un autre chauffeur.
const Set<String> kReassignReasons = {'vehicle_issue', 'other'};

const List<({String key, String label})> kDriverCancelReasons = [
  (key: 'client_unreachable', label: 'Client injoignable'),
  (key: 'client_absent', label: 'Client absent au point de départ'),
  (key: 'vehicle_issue', label: 'Problème avec mon véhicule'),
  (key: 'other', label: 'Autre'),
];
