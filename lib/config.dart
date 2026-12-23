import 'package:flutter/services.dart';
import 'package:yaml/yaml.dart';

class Config {
  static late String baseUrl;

  static Future<void> loadConfig() async {
    final configString = await rootBundle.loadString('config.yaml');
    final configData = loadYaml(configString);
    baseUrl = configData['api']['base_url'];
  }
}