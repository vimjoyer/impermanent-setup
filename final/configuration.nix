{ pkgs, lib, inputs, ... }:

{
  imports =
    [
      ./hardware-configuration.nix
    ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  
  services.openssh.enable = true;

  system.stateVersion = "23.05"; # Did you read the comment?

    users.users."vimjoyer" = {
    isNormalUser = true;
    initialPassword = "1";
    extraGroups = [ "wheel" ]; # Enable ‘sudo’ for the user.
  };

  # if you get an error about postDeviceCommands no longer available (26.05 or
  # unstable), read further
  boot.initrd.postDeviceCommands = lib.mkAfter ''
    mkdir /btrfs_tmp
    mount /dev/root_vg/root /btrfs_tmp
    if [[ -e /btrfs_tmp/root ]]; then
        mkdir -p /btrfs_tmp/old_roots
        timestamp=$(date --date="@$(stat -c %Y /btrfs_tmp/root)" "+%Y-%m-%-d_%H:%M:%S")
        mv /btrfs_tmp/root "/btrfs_tmp/old_roots/$timestamp"
    fi

    delete_subvolume_recursively() {
        IFS=$'\n'
        for i in $(btrfs subvolume list -o "$1" | cut -f 9- -d ' '); do
            delete_subvolume_recursively "/btrfs_tmp/$i"
        done
        btrfs subvolume delete "$1"
    }

    for i in $(find /btrfs_tmp/old_roots/ -maxdepth 1 -mtime +30); do
        delete_subvolume_recursively "$i"
    done

    btrfs subvolume create /btrfs_tmp/root
    umount /btrfs_tmp
  '';
  # only uncomment this if you are on 26.05 or nixos-unstable, and remove the previous block
  # boot.initrd.systemd = {
  #   initrdBin = with pkgs; [
  #     btrfs-progs
  #     coreutils
  #     util-linux
  #     findutils
  #   ];
  #
  #   services.prune-subvolumes = {
  #     requiredBy = [ "initrd.target" ];
  #     before = [ "local-fs-pre.target" ];
  #     after = [
  #       "initrd-root-device.target"
  #       "systemd-hibernate-resume.service"
  #     ];
  #     unitConfig.DefaultDependencies = false;
  #     serviceConfig.Type = "oneshot";
  #     script = ''
  #       mkdir /btrfs_tmp
  #       mount /dev/mapper/root_vg-root /btrfs_tmp
  #       if [[ -e /btrfs_tmp/root ]]; then
  #         mkdir -p /btrfs_tmp/old_roots
  #         timestamp=$(date --date="@$(stat -c %Y /btrfs_tmp/root)" "+%Y-%m-%-d_%H:%M:%S")
  #         mv /btrfs_tmp/root "/btrfs_tmp/old_roots/$timestamp"
  #       fi
  #
  #       delete_subvolume_recursively() {
  #         IFS=$'\n'
  #         for i in $(btrfs subvolume list -o "$1" | cut -f 9- -d ' '); do
  #           delete_subvolume_recursively "/btrfs_tmp/$i"
  #         done
  #         btrfs subvolume delete "$1"
  #       }
  #
  #       for i in $(find /btrfs_tmp/old_roots/ -maxdepth 1 -mtime +30); do
  #         delete_subvolume_recursively "$i"
  #       done
  #
  #       btrfs subvolume create /btrfs_tmp/root
  #       umount /btrfs_tmp
  #     '';
  #   };
  # };

  fileSystems."/persist".neededForBoot = true;
  environment.persistence."/persist/system" = {
    hideMounts = true;
    directories = [
      "/etc/nixos"
      "/var/log"
      "/var/lib/bluetooth"
      "/var/lib/nixos"
      "/var/lib/systemd/coredump"
      "/etc/NetworkManager/system-connections"
      { directory = "/var/lib/colord"; user = "colord"; group = "colord"; mode = "u=rwx,g=rx,o="; }
    ];
    files = [
      "/etc/machine-id"
      { file = "/var/keys/secret_file"; parentDirectory = { mode = "u=rwx,g=,o="; }; }
    ];
  };

  programs.fuse.userAllowOther = true;
  home-manager = {
    extraSpecialArgs = {inherit inputs;};
    users = {
      "vimjoyer" = import ./home.nix;
    };
  };

}
