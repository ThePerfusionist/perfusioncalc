# ProGuard / R8 rules for PerfusionCalc release builds
# =====================================================
#
# Intentionally empty. Up to v0.4.50 this file kept Gson's generic signatures
# (-keepattributes Signature) and the classes of flutter_local_notifications:
# without them every SCHEDULED notification crashed the release build with
# "Missing type parameter". The re-dose alarm and that plugin were removed in
# v0.4.51, nothing in the app uses Gson any more.
#
# If a plugin that (de)serialises through Gson comes back, so do the rules:
# see the history of this file. The failure only shows in a release build.
