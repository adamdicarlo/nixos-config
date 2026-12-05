# PC Engines APU2: AMD GX-412TC, 3x Intel i210/i211 (igb), coreboot/SeaBIOS
# (legacy BIOS boot, no UEFI), serial console only (DB9, 115200 8N1).
{modulesPath, ...}: {
  imports = [(modulesPath + "/installer/scan/not-detected.nix")];

  nixpkgs.hostPlatform = "x86_64-linux";

  boot = {
    initrd.availableKernelModules = [
      "ahci"
      "ehci_pci"
      "ohci_pci"
      "sd_mod"
      "sdhci_pci"
      "usb_storage"
      "xhci_pci"
    ];
    kernelModules = ["kvm-amd"];
    kernelParams = ["console=ttyS0,115200n8"];

    loader.grub = {
      enable = true;
      # grub.devices is set by disko from the EF02 partition.
      configurationLimit = 10;
      extraConfig = ''
        serial --unit=0 --speed=115200 --word=8 --parity=no --stop=1
        terminal_input serial
        terminal_output serial
      '';
    };
  };

  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;
}
