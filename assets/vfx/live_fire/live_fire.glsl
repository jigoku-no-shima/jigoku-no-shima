#[versions]

curl = "#define CURL";
flow = "#define FLOW";
divide = "#define DIVIDE";
press = "#define PRESS";
settle = "#define SETTLE";
heat = "#define HEAT";
shown = "#define SHOWN";
glow = "#define GLOW";
seed = "#define SEED";

#[compute]

#version 450

#VERSION_DEFINES

#define COOLS_ALONE
#include "res://assets/vfx/live_fire/live_fire_passes.glslinc"
