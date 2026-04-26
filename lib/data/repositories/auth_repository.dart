import 'package:ride_on/core/services/http.dart';
import 'package:ride_on/core/extensions/workspace.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/services/config.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required Function(String verificationId) onCodeSent,
    required Function(FirebaseAuthException e) onVerificationFailed,
    required Function(PhoneAuthCredential credential) onVerificationCompleted,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: onVerificationCompleted,
      verificationFailed: onVerificationFailed,
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId);
      },
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  Future<String?> signInWithOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      UserCredential userCredential =
          await _auth.signInWithCredential(credential);
      return await userCredential.user?.getIdToken();
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> login(
      {required String phoneNumber, required String phoneCountry}) async {
    if (!phoneCountry.startsWith("+")) {
      phoneCountry = '+$phoneCountry';
    }
    try {
      final data = {
        "phone": phoneNumber,
        "phone_country": phoneCountry,
      };
      var response = await httpPost(Config.sendMobileLoginOtp, data,
          context: navigatorKey.currentContext!);
      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> userAuthenticateLogin(
      {required String phoneNumber,
      required String phoneCountry,
      required String otpValue,
      String? userType,
      String? firebaseToken}) async {
    if (!phoneCountry.startsWith("+")) {
      phoneCountry = '+$phoneCountry';
    }
    try {
      final data = {
        "phone": phoneNumber,
        "phone_country": phoneCountry,
        "otp_value": otpValue,
        "user_type": userType ?? "user",
      };
      if (firebaseToken != null) {
        data['firebase_token'] = firebaseToken;
        data['firebase_auth'] = "1";
      }
      var response = await httpPost(Config.userMobileLogin, data,
          context: navigatorKey.currentContext!);
      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> signUp(
      {BuildContext? context,
      String? name,
      String? phoneNumber,
      String? email,
      String? phoneCountry,
      String? defaultCountry,
      String? userType,
      String? firebaseToken}) async {
    if (!phoneCountry!.startsWith("+")) {
      phoneCountry = '+$phoneCountry';
    }
    final data = {
      'phone': phoneNumber,
      'email': email,
      "phone_country": phoneCountry,
      "default_country": defaultCountry,
      "first_name": name,
      "user_type": userType ?? "user",
    };
    if (firebaseToken != null) {
      data['firebase_token'] = firebaseToken;
      data['firebase_auth'] = "1";
    }
    final response = await httpPost(Config.registerUser, data,
        context: navigatorKey.currentContext!);
    return response;
  }

  Future<Map<String, dynamic>> changeEmail({String? email}) async {
    try {
      var data = {"email": email};
      var response = await httpPost(Config.checkEmail, data,
          context: navigatorKey.currentContext!);
      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> forChangeEmail({
    otp,
    email,
  }) async {
    try {
      var response = await httpPost(
          Config.changeEmail, {"email": email, "otp_value": otp},
          context: navigatorKey.currentContext!);
      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> resendEmailOtpForChange(
      Map<String, dynamic> data) async {
    try {
      var response = await httpPost(Config.resendTokenEmailChange, data,
          context: navigatorKey.currentContext!);
      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> otpVerify(
      {String? phone,
      String? otpValue,
      String? countryCode,
      String? email,
      String? resetToken,
      bool? changeEmail,
      bool? changeMobile,
      String? defaultCountry,
      String? firebaseToken}) async {
    if (!countryCode!.startsWith("+")) {
      countryCode = '+$countryCode';
    }
    try {
      final data = {
        "phone": phone,
        "otp_value": otpValue,
        "phone_country": countryCode
      };
      if (firebaseToken != null) {
        data['firebase_token'] = firebaseToken;
        data['firebase_auth'] = "1";
      }
      var response = await httpPost(Config.otpVerification, data,
          context: navigatorKey.currentContext!);

      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> resendOtp({
    String? phone,
    String? phoneCountry,
  }) async {
    if (!phoneCountry!.startsWith("+")) {
      phoneCountry = '+$phoneCountry';
    }

    try {
      var response = await httpPost(
          context: navigatorKey.currentContext!,
          Config.resendOtp,
          {"phone": phone, "phone_country": phoneCountry});

      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> socialLogin({
    required String displayName,
    required String email,
    required String id,
    required String profileImage,
    required String loginType,
    required String identityToken,
    required String authorizationCode,
    String? userType,
  }) async {
    try {
      Map<String, String> postData = {
        "displayName": displayName,
        "email": email,
        "id": id,
        "profile_image": profileImage,
        "login_type": loginType,
        "identityToken": identityToken,
        "authorizationCode": authorizationCode,
        "user_type": userType ?? "user"
      };
      var response = await httpPost(
          context: navigatorKey.currentContext!, Config.socialLogin, postData);
      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> changePhone({
    String? phone,
    String? countryCode,
    String? defaultCode,
    String? socialEmail,
  }) async {
    if (!countryCode!.startsWith("+")) {
      countryCode = '+$countryCode';
    }
    try {
      var data = {
        "phone": phone,
        "phone_country": countryCode,
        "default_country": defaultCode,
      };
      var response = await httpPost(
          context: navigatorKey.currentContext!,
          Config.checkMobileNumber,
          data);
      return response;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> forChangePhoneNumber(
      {number, cuntryCode, otp, defaultCountry, String? firebaseToken}) async {
    if (!cuntryCode!.startsWith("+")) {
      cuntryCode = '+$cuntryCode';
    }

    try {
      Map<String, dynamic> map = {
        "phone": number,
        "phone_country": cuntryCode,
        "otp_value": otp,
        "default_country": defaultCountry,
      };
      if (firebaseToken != null) {
        map['firebase_token'] = firebaseToken;
        map['firebase_auth'] = "1";
      }
      var response = await httpPost(
          context: navigatorKey.currentContext!,
          Config.changeMobileNumber,
          map);
      return response;
    } catch (e) {
      rethrow;
    }
  }
}
