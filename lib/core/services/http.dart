import 'dart:async';
import 'dart:convert';
import 'package:ride_on/core/extensions/workspace.dart';
import 'package:flutter/material.dart' show BuildContext;
import 'package:flutter/foundation.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import '../../app/route_settings.dart';
import '../../presentation/cubits/logout_cubit.dart';
import '../../presentation/screens/Auth/login_screen.dart';
import '../utils/common_widget.dart';
import 'config.dart';
import 'data_store.dart';

bool connectionLost = false;
String latitudeGlobal = '';
String longitudeGlobal = '';
bool shouldLogout = false;

Future<dynamic> httpPost(path, data, {required BuildContext context}) async {
  try {
    String apiBaseUrl = Config.baseUrl;
    var url = apiBaseUrl + path;
    if (bearerToken.isEmpty) {
      bearerToken = await generateToken() ?? "";
    }
    var headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/83.0.4103.106 Mobile Safari/537.36',
      "Authorization": "Bearer $bearerToken",
    };

    data['module_id'] = "2";
    data['user_type'] ??= "user";
    data['latitude'] = latitudeGlobal;
    data['longitude'] = longitudeGlobal;
    data['token'] ??= token;

    debugPrint('--- HTTP POST ---');
    debugPrint('URL: $url');
    debugPrint('Payload: ${jsonEncode(data)}');

    var response = await http.post(
      Uri.parse(url),
      headers: headers,
      body: jsonEncode(data),
    );

    debugPrint('Status Code: ${response.statusCode}');

    dynamic responseData;
    String responseString = const Utf8Codec().decode(response.bodyBytes);
    try {
      responseData = json.decode(responseString);
    } catch (e) {
      debugPrint('JSON Decoding Error: $e');
      debugPrint('Raw Response (First 200 chars): ${responseString.length > 200 ? responseString.substring(0, 200) : responseString}');
      if (response.statusCode == 403) {
        return {"error": "Access Denied (403). Please contact server admin."};
      }
      return {"error": "Unexpected server response (Format Error)."};
    }

    debugPrint('Response Body: $responseData');

    if (response.statusCode == 498) {

      final newToken = await generateToken();
      if (newToken != null) {
        bearerToken = newToken;
        headers["Authorization"] = "Bearer $newToken";
        response = await http.post(
          Uri.parse(url),
          headers: headers,
          body: jsonEncode(data),
        );

        responseData =
            json.decode(const Utf8Codec().decode(response.bodyBytes));
        debugPrint('--- Retried HTTP POST (498) ---');
        debugPrint('New Status Code: ${response.statusCode}');
        debugPrint('New Response Body: $responseData');
      } else {
        return {"error": "Token regeneration failed"};
      }
    }

    if (response.statusCode == 419) {
      showErrorToastMessage("Session expired. Please log in again.");
      Future.delayed(const Duration(seconds: 1), () {
        clearData(navigatorKey.currentContext!);
        goToWithClear(const LoginScreen());
      });
    }

    return responseData;
  } catch (err) {
    debugPrint('--- HTTP POST ERROR ---');
    debugPrint('Error: $err');
    return {"error": "Something went wrong: $err"};
  }
}



Future<dynamic> httpGet(String path, Map<String, dynamic> data,
    {required BuildContext context}) async {
  dynamic responsegetData;
  try {
    String apiBaseUrl = Config.baseUrl;
    var url = apiBaseUrl + path;

    if (bearerToken.isEmpty) {
      bearerToken = await generateToken() ?? "";
    }
    var headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/83.0.4103.106 Mobile Safari/537.36',
      'x-auth-token': token,
      'Authorization': "Bearer $bearerToken",
    };
    data['module_id'] = "2";
    data['user_type'] ??= "user";
    data['latitude'] = latitudeGlobal;
    data['longitude'] = longitudeGlobal;
    data['time_zone'] = "";
    String queryString = Uri(
        queryParameters:
            data.map((key, value) => MapEntry(key, value.toString()))).query;
    var fullUrl = "$url?$queryString";
    debugPrint('--- HTTP GET ---');
    debugPrint('URL: $fullUrl');

    var response = await http
        .get(Uri.parse(fullUrl), headers: headers)
        .timeout(const Duration(seconds: 15)); // Timeout after 15 seconds

    debugPrint('Status Code: ${response.statusCode}');

    dynamic responseData;
    String responseString = const Utf8Codec().decode(response.bodyBytes);

    if (response.statusCode == 200) {
      try {
        responseData = json.decode(responseString);
      } catch (e) {
        debugPrint('JSON Decoding Error (200): $e');
        return {"error": "Response format error (200 OK but not JSON)."};
      }
      debugPrint('Response Body: $responseData');
      responsegetData = responseData;
    } else if (response.statusCode == 498) {
      final newToken = await generateToken();
      if (newToken != null) {
        bearerToken = newToken;
        headers['Authorization'] = "Bearer $bearerToken";
        response = await http.get(Uri.parse(fullUrl), headers: headers);
        responseString = const Utf8Codec().decode(response.bodyBytes);
        responseData = json.decode(responseString);
        debugPrint('--- Retried HTTP GET (498) ---');
        debugPrint('New Status Code: ${response.statusCode}');
        debugPrint('New Response Body: $responseData');
      } else {
        showErrorToastMessage("Token regeneration failed.");
        return {"error": "Token regeneration failed"};
      }
    } else {
      try {
        responseData = json.decode(responseString);
      } catch (e) {
        debugPrint('JSON Decoding Error (${response.statusCode}): $e');
        debugPrint('Raw Error Body: ${responseString.length > 200 ? responseString.substring(0, 200) : responseString}');
        if (response.statusCode == 403) {
          return {"error": "Access Denied (403). Server rejected the request."};
        }
        return {"error": "Server error (${response.statusCode})."};
      }
      debugPrint('Error Response Body: $responseData');
      responsegetData = responseData;

      if (response.statusCode == 419) {
        showErrorToastMessage("Session expired. Please log in again.");
        Future.delayed(const Duration(seconds: 1), () {
          clearData(navigatorKey.currentContext!);
          goToWithClear(const LoginScreen());
        });
      }
    }
  } on TimeoutException {
    debugPrint('--- HTTP GET TIMEOUT ---');
    responsegetData = {'error': "Request timed out. Please try again."};
  } catch (e) {
    debugPrint('--- HTTP GET ERROR ---');
    debugPrint('Error: $e');
    responsegetData = {'error': "Something went wrong: $e"};
  }

  return responsegetData;
}

Future<String?>? _tokenFuture;
Future<String?> generateToken() async {
  if (_tokenFuture != null) {
    return _tokenFuture;
  }

  final completer = Completer<String?>();
  _tokenFuture = completer.future;

  try {
    const String url = '${Config.baseUrlForBearer}${Config.generateToken}';
    const Map<String, String> headers = {
      "Content-Type": "application/json",
      "Accept": "application/json",
      "User-Agent":
          "Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/83.0.4103.106 Mobile Safari/537.36",
    };


    Map<String, dynamic> body = {
      "secret": Config.secretKey,
      "user_token": token
    };
    

    final response = await http.post(
      Uri.parse(url),
      headers: headers,
      body: jsonEncode(body),
    );

    final data = json.decode(response.body);
    if (response.statusCode == 200) {
      final token = data['data']["token"].toString();
      bearerToken = token;
      
      box.put("bearerToken", token);
      completer.complete(token);
    } else if (response.statusCode == 419) {
      showErrorToastMessage("Session expired. Please log in again.");
      Future.delayed(const Duration(seconds: 1), () {
        clearData(navigatorKey.currentContext!);
        goToWithClear(const LoginScreen());
      });
    } else {
      
      completer.complete(null);
    }
  } catch (e) {
    
    completer.complete(null);
  } finally {
    _tokenFuture = null;
  }

  return await completer.future;
}
