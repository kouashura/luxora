const int kDriverMaxWaitMinutes = 10;
const int kNoShowFee = 1000;

const List<({String key, String label})> kDriverCancelReasons = [
  (key: 'client_unreachable', label: 'Client injoignable'),
  (key: 'client_absent', label: 'Client absent au point de départ'),
  (key: 'vehicle_issue', label: 'Problème avec mon véhicule'),
  (key: 'other', label: 'Autre'),
];
