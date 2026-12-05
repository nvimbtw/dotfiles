#!/bin/bash

selection=$(mpc listall --format '%artist% - %title%' | marble-menu -i -p "Select Song")

if [ -n "$song" ]; then
    mpc add "$song"
fi
