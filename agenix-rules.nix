let
  carbo = ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB3fAS34JeKTKLFR2gm9sR1NZxH6GrPPyJHAe1eUJGOf"];
  opti = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMdkMQXU0GnQrywSxdWR32tY85EvkNBDWT40SbyvU3qX"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICfEJnE9WhKq0zE+italQUTe1aD8i78agvJqxvKiYwQL"
  ];

  roddy = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPj2CikmnUiNKfgQQiyU1bvM7r1C5JFc3iRUWIhPeozz root@roddy";

  oddsy = ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHO8tDscK+QGgKQkhqjDdUwrjbwTkKEPNKHuh/LpPdwx root@oddsy"];

  echo = ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK3gBiTp8Yh+FKP6rfMuWw5buRjFR0KAsqNK66UGXeRj"];

  personalMachines = carbo ++ opti;
  personalUsers = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEbs7eDyOmFy3rZV4zCI6Pz+5srASislwVs36/XcM4sq" # adam@carbo
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDAmnxtjriZ/yJPYaVjT4INvuf5n6/SAzoRgqnQoopEj" # adam@opti
  ];
  personalKeys = personalUsers ++ personalMachines;

  naryKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDfGCziT8Dl41xDwDM3MkXPlaGbOXxfbUCiPPhISYH9j root@nary"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINsDwj67j3w/SMTLiS8b/d5Tn2LvSp09ks1PTBYlLNVe adam@nary"
  ];
in {
  "secrets/cloudflare_email.age".publicKeys = personalKeys;
  "secrets/cloudflare_api_key.age".publicKeys = [roddy] ++ personalKeys;
  "secrets/roddy_pppoe_user.age".publicKeys = [roddy] ++ personalKeys;
  "secrets/roddy_pppoe_secrets.age".publicKeys = [roddy] ++ personalKeys;
  "secrets/roddy_wg_private_key.age".publicKeys = [roddy] ++ personalKeys;
  "secrets/sabnzbd.ini.age".publicKeys = personalKeys;
  "secrets/thelounge_b2_env.age".publicKeys = personalKeys;

  "secrets/restic_opti_password.age".publicKeys = personalKeys;
  "secrets/restic_opti_b2_env.age".publicKeys = personalKeys;
  "secrets/restic_server_htpasswd.age".publicKeys = personalKeys;

  "secrets/restic_echo_password.age".publicKeys = echo ++ personalUsers;
  "secrets/restic_echo_b2_env.age".publicKeys = echo ++ personalUsers;
  "secrets/restic_echo_rest_env.age".publicKeys = echo ++ personalUsers;

  "secrets/fastmail_smtp_password.age".publicKeys = echo ++ personalKeys;
  "secrets/alert_user_email.age".publicKeys = echo ++ personalKeys;
  "secrets/alert_sender_email.age".publicKeys = echo ++ personalKeys;
  "secrets/alert_recipient_email.age".publicKeys = echo ++ personalKeys;

  "secrets/ncps_signing_key.age".publicKeys = oddsy ++ personalUsers;

  "secrets/s1_mgmt_token.age".publicKeys = naryKeys;
  "secrets/s1_customer_id.age".publicKeys = naryKeys;
}
