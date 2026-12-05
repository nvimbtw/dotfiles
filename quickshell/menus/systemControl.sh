#!/bin/bash

options="Suspend\nReboot\nShutdown"

chosen=$(echo -e "$options" | marble-menu -p "System:")

case $chosen in
    "Suspend")
        systemctl suspend
        ;;
    "Reboot")
        systemctl reboot
        ;;
    "Shutdown")
        systemctl poweroff
        ;;
esac
