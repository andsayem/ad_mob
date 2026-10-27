import 'package:flutter/material.dart';

/// Pro-gated capabilities a free user can unlock one at a time by watching a
/// rewarded ad. Every `runProAction` call names the feature it belongs to.
///
/// The enum `name` is persisted — rename values only with a migration.
enum ProFeature {
  deploys(
    'Deploy actions',
    'Trigger, publish, cancel, lock & delete deploys',
    Icons.rocket_launch_rounded,
  ),
  siteSettings(
    'Site settings',
    'Rename the site, edit build settings, purge cache',
    Icons.tune_rounded,
  ),
  envVars(
    'Environment variables',
    'Create, edit & delete variables',
    Icons.vpn_key_rounded,
  ),
  hooks('Hooks', 'Build hooks & deploy notifications', Icons.webhook_rounded),
  forms('Forms', 'Manage forms & submissions', Icons.dynamic_form_rounded),
  snippets('Snippets', 'Create, edit & delete snippets', Icons.code_rounded);

  const ProFeature(this.label, this.description, this.icon);

  final String label;
  final String description;
  final IconData icon;

  static ProFeature? fromName(String name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}
