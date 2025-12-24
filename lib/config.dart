// config.dart
class AppConfig {

  
  // Change this only once when your backend IP/port changes
  static const String baseUrl = "http://10.63.161.76:5000";


  // ✅ Helper function to build endpoints
  static String endpoint(String path) {
     return "$baseUrl$path";
  }
}
