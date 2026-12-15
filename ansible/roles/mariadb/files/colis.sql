SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS colis (
  id INT AUTO_INCREMENT PRIMARY KEY,
  reference VARCHAR(20) NOT NULL UNIQUE,
  destination VARCHAR(100) NOT NULL,
  statut VARCHAR(50) NOT NULL
);

INSERT IGNORE INTO colis (reference, destination, statut) VALUES
  ('ORN-0001', 'Paris', 'Livré'),
  ('ORN-0002', 'Marseille', 'En transit'),
  ('ORN-0003', 'Lyon', 'En préparation'),
  ('ORN-0004', 'Lille', 'En transit'),
  ('ORN-0005', 'Bordeaux', 'Livré');
