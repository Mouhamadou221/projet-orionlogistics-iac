<?php
$config = require __DIR__ . '/../config.php';

$pdo = new PDO(
    "mysql:host={$config['db_host']};dbname={$config['db_name']};charset=utf8mb4",
    $config['db_user'],
    $config['db_password']
);
$colis = $pdo->query('SELECT reference, destination, statut FROM colis')->fetchAll();
?>
<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="utf-8">
  <title>OrionLogistics</title>
</head>
<body>
  <h1>OrionLogistics - Suivi de colis</h1>
  <p>Serveur web : <strong><?= gethostname() ?></strong></p>
  <p>Environnement : <strong><?= $config['environment'] ?></strong></p>
  <table border="1">
    <tr><th>Référence</th><th>Destination</th><th>Statut</th></tr>
    <?php foreach ($colis as $c): ?>
    <tr>
      <td><?= htmlspecialchars($c['reference']) ?></td>
      <td><?= htmlspecialchars($c['destination']) ?></td>
      <td><?= htmlspecialchars($c['statut']) ?></td>
    </tr>
    <?php endforeach; ?>
  </table>
</body>
</html>
