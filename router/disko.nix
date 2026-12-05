# GPT + BIOS boot partition (SeaBIOS has no UEFI) + ext4 root, on the
# internal 64 GB mSATA SSD (Transcend TS64GMSA230S).
#
# The disk is named "ssd" (partition labels disk-ssd-*) so it can never be
# confused with the original USB-stick install, which uses disk-main-*. That
# stick is kept as a bootable fallback.
{
  disko.devices.disk.ssd = {
    type = "disk";
    device = "/dev/disk/by-id/ata-TS64GMSA230S_H098900360";
    content = {
      type = "gpt";
      partitions = {
        bios = {
          size = "1M";
          type = "EF02";
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
            mountOptions = ["noatime"];
          };
        };
      };
    };
  };
}
