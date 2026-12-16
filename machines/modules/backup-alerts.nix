# Email alerts for failed restic backups.
#
# Every job in services.restic.backups gets an OnFailure hook that mails the
# failed run's journal through Fastmail's SMTP submission. The SMTP login,
# sender, and recipient addresses come from agenix secrets. A run skipped by a
# unit condition (e.g. echo's ConditionACPower) doesn't count as a failure and
# sends nothing.
#
# There's no mail queue, so an alert is lost if the machine can't reach
# Fastmail at the time.
#
# Test with: sudo systemctl start backup-failure-email@restic-backups-b2.service
{
  config,
  lib,
  pkgs,
  ...
}: let
  host = config.networking.hostName;
  secrets = config.age.secrets;

  msmtprc = pkgs.writeText "backup-alerts-msmtprc" ''
    account default
    auth on
    tls on
    tls_starttls off
    host smtp.fastmail.com
    port 465
    passwordeval cat ${secrets.fastmail_smtp_password.path}
  '';
in {
  age.secrets = {
    fastmail_smtp_password.file = ../../secrets/fastmail_smtp_password.age;
    alert_sender_email.file = ../../secrets/alert_sender_email.age;
    alert_user_email.file = ../../secrets/alert_user_email.age;
    alert_recipient_email.file = ../../secrets/alert_recipient_email.age;
  };

  systemd.services =
    {
      "backup-failure-email@" = {
        description = "Email alert for failed %i";
        path = [config.systemd.package pkgs.msmtp];
        scriptArgs = "%i";
        script = ''
          unit="$1"
          user=$(< ${secrets.alert_user_email.path})
          sender=$(< ${secrets.alert_sender_email.path})
          recipient=$(< ${secrets.alert_recipient_email.path})
          invocation=$(systemctl show --property=InvocationID --value "$unit")
          {
            echo "From: ${host} backups <$sender>"
            echo "To: $recipient"
            echo "Subject: [${host}] $unit failed"
            echo "Content-Type: text/plain; charset=utf-8"
            echo
            systemctl status --no-pager --full --lines=0 "$unit" || true
            echo
            if [ -n "$invocation" ]; then
              journalctl --no-pager --output=short-iso --lines=100 \
                _SYSTEMD_INVOCATION_ID="$invocation"
            else
              journalctl --no-pager --output=short-iso --lines=100 --unit="$unit"
            fi
          } | msmtp --file=${msmtprc} --from="$sender" --user="$user" --read-recipients
        '';
        serviceConfig.Type = "oneshot";
      };
    }
    // lib.mapAttrs' (name: _:
      lib.nameValuePair "restic-backups-${name}" {
        onFailure = ["backup-failure-email@%n.service"];
      })
    config.services.restic.backups;
}
