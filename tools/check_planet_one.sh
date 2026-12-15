#!/usr/bin/env bash
# Targeted coverage for the integrated journey. Import with godot --headless --import first.
set -euo pipefail
cd "$(dirname "$0")/.."
suites=(goal_audit extras achievements decor steam cradle_mode planting_gone
  story_arc shard_return verdance_coverage last_verdance homeward planets_gate journey chapters onboard auto_grow camera_bot
  rid_threads story_flags_reset l10n stations stations_setup orbit_save crew_v6 v8bot cell_verdure
  parts_feedback pickup_glow hex_leftovers hud g11_robots v4bots ship ship_solid hub hub_plan planet_anvil planet_ochre ochre_haul planet_tidewell planet_rime p_seas_sites planet_data
  dock_clearance subtitle_place subtitles record_transport pickup_resume interact_priority campaign_parts planet_money garden_save bale_resume magnet_sweep press_rule bale_handoff jump first_cd_guide sky_clarity sky_sphere sphere_lens sphere_move sphere_shell
  bellford wend_skyline outposts eggs2 base_arrival wend_outpost guide checklist_focus guide_clarity v1guide_guidance v11film waypoint_trail qafix
  beam_rules crash_site wren far_yard orbit_handoff site_reach_reload hub_sites shuttle shuttle_delivery pace unattended_base first_hour v10ui profiles profile_rewards remote_progress away_objectives route_goals tier_guidance missions v5map perf_scans old_chain_saves sphere_water_look field
  offline_gone service_road bellford_crew haul_bridge_load crew_handoff haul_scale haul_street bale_access early_haul bot_life claude_q06 depot_resume bot_fabricator machine_art opening_pace events event_save events_save planet_junk curiosities robot_builder ui6 v3clear
  rocket_picker rocket_picker_input crew_scale homecoming junk_looks planet_globe story_reasons
  launch_affordability launch_jobs research requests_board big_num verdance_departure verdance_lift economy ui_fit v6pace system_map orbit_keepsakes loader_planets v3qa overlay_keys intro_globe core_charge verdance_ending pad_screens
  lumi_detail lumi_hover lumi_style worker_detail worker_load worker_visual designs planet_robots specialist_detail locker_interface locker_rewards glim glim_designs
  glim_guide glim_art glim_spill glim_projection glim_hat_finds glim_repair
  museum_route tunes_picker music_rules tunes secret_cds scratched_cds radio_music sale_feedback
  salvage_models shopfronts dead_power street_litter litter_fade town_green town_life future_sphere job_fx street_regrowth street_shading waterfront_props
  thermal_control climate_upgrades rain_bed rainfall pod_batch pod_cabin)
printf -v paths 'res://tests/test_%s.gd,' "${suites[@]}"
# GUT can skip a script with a parse error and still exit zero.
log="$(mktemp)"
trap 'unlink "$log"' EXIT
godot --headless --path . -s addons/gut/gut_cmdln.gd "-gtest=${paths%,}" -gexit -glog=1 2>&1 | tee "$log"
if ! awk -f tools/check_gut_log.awk "$log"; then
  echo "Engine error in first-planet regression log" >&2
  exit 1
fi
for suite in "${suites[@]}"; do
  if ! grep -Fq "res://tests/test_${suite}.gd" "$log"; then
    echo "Missing test suite: $suite" >&2
    exit 1
  fi
done
