import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = "https://neurotrack-backend-5wz0.onrender.com/";
  // static const String baseUrl = "http://192.168.0.119:8000/";

  static Future<Map<String, dynamic>> signup(
    String email,
    String password,
    String fullName,
  ) async {
    final url = Uri.parse('${baseUrl}auth/signup');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
          'full_name': fullName,
        }),
      );

      if (response.statusCode >= 400) {
        return {'detail': 'Error ${response.statusCode}: ${response.body}'};
      }

      return jsonDecode(response.body);
    } catch (e) {
      return {'detail': 'Connection failed: $e'};
    }
  }

  static Future<Map<String, dynamic>> signin(
    String email,
    String password,
  ) async {
    final url = Uri.parse('${baseUrl}auth/signin');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );

      if (response.statusCode >= 400) {
        return {'detail': 'Error ${response.statusCode}: ${response.body}'};
      }

      return jsonDecode(response.body);
    } catch (e) {
      return {'detail': 'Connection failed: $e'};
    }
  }

  static Future<Map<String, dynamic>> getProfile(String email) async {
    final url = Uri.parse('${baseUrl}profile?email=$email');
    try {
      final response = await http.get(url);
      if (response.statusCode >= 400) {
        return {'detail': 'Error ${response.statusCode}: ${response.body}'};
      }
      return jsonDecode(response.body);
    } catch (e) {
      return {'detail': 'Connection failed: $e'};
    }
  }

  static Future<Map<String, dynamic>?> getLatestSession(String email) async {
    final url = Uri.parse('${baseUrl}sessions/latest?email=$email');
    try {
      final response = await http.get(url);
      if (response.statusCode >= 400) return null;
      final data = jsonDecode(response.body);
      if (data == null) return null;
      return data;
    } catch (e) {
      return null;
    }
  }

  static Future<List<dynamic>> getHistory(String email, {int limit = 10, int offset = 0}) async {
    final url = Uri.parse('${baseUrl}sessions/history?email=$email&limit=$limit&offset=$offset');
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 15));
      if (response.statusCode >= 400) return [];
      return jsonDecode(response.body);
    } catch (e) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> updateProfile({
    required String email,
    required String fullName,
    required int age,
    required String gender,
    String? avatarUrl,
  }) async {
    final url = Uri.parse('${baseUrl}profile/update?email=$email');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'full_name': fullName,
          'age': age,
          'gender': gender,
          'avatar_url': avatarUrl,
        }),
      );

      return jsonDecode(response.body);
    } catch (e) {
      return {'detail': 'Update failed: $e'};
    }
  }

  static Future<String?> uploadAvatar(String email, String filePath) async {
    final url = Uri.parse('${baseUrl}profile/upload?email=$email');
    try {
      var request = http.MultipartRequest('POST', url);
      request.files.add(await http.MultipartFile.fromPath('file', filePath));

      var response = await request.send();
      if (response.statusCode == 200) {
        var responseData = await response.stream.bytesToString();
        var data = jsonDecode(responseData);
        return data['url'];
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> predictVoice(
    String email,
    String filePath,
  ) async {
    final url = Uri.parse('${baseUrl}predict/voice?email=$email');
    try {
      var request = http.MultipartRequest('POST', url);
      request.files.add(await http.MultipartFile.fromPath('file', filePath));

      var response = await request.send();
      var responseData = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        return jsonDecode(responseData);
      } else {
        print("[Voice API Error] Status: ${response.statusCode}, Body: $responseData");
        try {
          return jsonDecode(responseData); // Return the error JSON (usually contains 'detail')
        } catch (_) {
          return {'detail': 'Server error ${response.statusCode}'};
        }
      }
    } catch (e) {
      print("[Voice API Exception] $e");
      return {'detail': 'Connection failed: $e'};
    }
  }

  static Future<Map<String, dynamic>?> predictSpiral(
    String email,
    String filePath,
  ) async {
    final url = Uri.parse('${baseUrl}predict/spiral?email=$email');
    try {
      var request = http.MultipartRequest('POST', url);
      request.files.add(await http.MultipartFile.fromPath('file', filePath));

      var response = await request.send();
      if (response.statusCode == 200) {
        var responseData = await response.stream.bytesToString();
        return jsonDecode(responseData);
      }
      return null;
    } catch (e) {
      print("[Spiral API Error] $e");
      return null;
    }
  }

  static Future<Map<String, dynamic>> predictTremor({
    required String email,
    required List<double> x,
    required List<double> y,
    required List<double> z,
    required List<int> timestamps,
  }) async {
    final url = Uri.parse('${baseUrl}predict/tremor');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'x_values': x,
          'y_values': y,
          'z_values': z,
          'timestamps': timestamps,
        }),
      );

      if (response.statusCode >= 400) {
        throw Exception('Server error ${response.statusCode}: ${response.body}');
      }

      return jsonDecode(response.body);
    } catch (e) {
      print("[Tremor API Error] $e");
      rethrow;
    }
  }
}
