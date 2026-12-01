import 'account.dart';

/// Comptes fictifs pour les versions de test. Aucun vrai secret.
List<Account> demoAccounts() => [
      Account(id: 'd1', issuer: 'Google Workspace', label: 'moi@exemple.com', secret: 'JBSWY3DPEHPK3PXP', group: 'Cloud'),
      Account(id: 'd2', issuer: 'Oracle Cloud', label: 'tenant-demo', secret: 'MFRGGZDFMZTWQ2LK', group: 'Cloud'),
      Account(id: 'd3', issuer: 'GitHub', label: 'dev-demo', secret: 'NBSWY3DPO5XXE3DE', group: 'Dev'),
      Account(id: 'd4', issuer: 'Microsoft 365', label: 'moi@exemple.com', secret: 'GEZDGNBVGY3TQOJQ', group: 'Messagerie'),
      Account(id: 'd5', issuer: 'Banque Démo', label: 'client 0042', secret: 'KRUGS4ZANFZSAYJA', group: 'Banque', digits: 8),
    ];
