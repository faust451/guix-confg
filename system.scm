;; This is an operating system configuration template
;; for a "desktop" setup without full-blown desktop
;; environments.

(use-modules
 (srfi srfi-1)
 (gnu)
 (gnu services databases)
 (gnu packages databases)
 (gnu services sysctl)
 (gnu services shepherd)
 (gnu packages shells)
 (gnu packages xfce)
 (gnu packages lxde)
 (gnu packages terminals)
 (gnu services sddm)
 (gnu services xorg)
 (gnu packages audio)
 (gnu packages linux)
 (gnu services docker)   ;; <--- 1. Add this import
 (gnu packages docker)
 (gnu home services sound)
 (gnu packages networking)
 (gnu packages freedesktop)
 (gnu packages web-browsers)
 (gnu packages haskell-apps)
 (nongnu packages linux)
 (nongnu system linux-initrd)
 ((services) #:prefix services:))

(use-service-modules desktop)
(use-package-modules bootloaders certs emacs emacs-xyz ratpoison
		     suckless xorg window-management)

;; Service and helper definitions live in modules/services.scm — see (use-modules (services)) above.

(operating-system
 (kernel linux)
 (initrd microcode-initrd)
 (firmware (list linux-firmware radeon-firmware))
 (kernel-arguments
  (append '("acpi.ec_no_wakeup=1") %default-kernel-arguments))
 (host-name "antelope")
 (timezone "Europe/Kiev")
 (keyboard-layout
  (keyboard-layout "us,ru" #:options '("grp:ctrl_alt_toggle")))
  
 ;; Use the UEFI variant of GRUB with the EFI System
 ;; Partition mounted on /boot/efi.
 (bootloader (bootloader-configuration
              (bootloader grub-efi-bootloader)
              (targets '("/boot/efi"))))

 ;; Assume the target root file system is la
 ;; and the EFI System Partition has UUID 1234-ABCD.
 (file-systems
  (append
   (list (file-system
	  (device (file-system-label "root"))
	  (mount-point "/")
	  (type "ext4"))
         (file-system
	  (device (file-system-label "BOOT"))
	  (mount-point "/boot/efi")
	  (type "vfat")))
   %base-file-systems))

 (swap-devices
  (list
   (swap-space
    (target (file-system-label "swap")))))

 (users (cons (user-account
	       (name "moon")
	       (comment "")
	       (shell (file-append zsh "/bin/zsh")) 
	       (group "users")
	       (supplementary-groups '("wheel" "input" "netdev" "audio" "video")))
              %base-user-accounts))

 ;; Sway is the only session installed; greetd starts it after login.
 (packages (append (list
                    ;; window manager
		    sway
		    swayidle
		    swaylock
		    dmenu
		    zsh
		    kmonad
		    bluez
		    blueman
                    ;; terminal emulator
                    foot
                    ;; for HTTPS access
                    )
                   %base-packages))

 ;; Use the "desktop" services, which include the X11
 ;; log-in service, networking with NetworkManager, and more.
 (services services:all-services)

 ;; Allow resolution of '.local' host names with mDNS.
 (name-service-switch %mdns-host-lookup-nss))
