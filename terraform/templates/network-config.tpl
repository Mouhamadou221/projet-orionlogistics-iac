version: 2
ethernets:
  nat:
    match:
      macaddress: "${mac_nat}"
    dhcp4: true
  interne:
    match:
      macaddress: "${mac_internal}"
    dhcp4: false
    addresses:
      - ${ip_cidr}
