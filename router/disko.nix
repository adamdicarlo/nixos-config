# GPT + BIOS boot partition (SeaBIOS has no UEFI) + ext4 root.
#
# TODO: set `device` to the USB stick's /dev/disk/by-id path before installing.
# Later, when moving to the internal 64 GB mSATA, point it at that instead.
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/usb-SanDisk_Extreme_4C530000150810117003-0:0";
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
