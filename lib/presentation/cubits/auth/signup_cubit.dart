// ignore_for_file: use_build_context_synchronously

import 'package:ride_on/domain/entities/login_data.dart';
import 'package:ride_on/data/repositories/auth_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ride_on/presentation/cubits/auth/user_authenticate_cubit.dart';

abstract class AuthSignUpState extends Equatable {
  @override
  List<Object?> get props => [];
}

class SignUpInitial extends AuthSignUpState {}

class SignUpLoading extends AuthSignUpState {}

class SignUpSuccess extends AuthSignUpState {
  final LoginModel loginModel;
  SignUpSuccess(this.loginModel);

  @override
  List<Object?> get props => [loginModel];
}

class SignUpFailure extends AuthSignUpState {
  final String error;
  SignUpFailure(this.error);
}

class SignUpOtpSent extends AuthSignUpState {
  final String verificationId;
  final Map<String, String?> signUpData;
  SignUpOtpSent(this.verificationId, this.signUpData);
  @override
  List<Object?> get props => [verificationId, signUpData];
}

class AuthSignUpCubit extends Cubit<AuthSignUpState> {
  final AuthRepository repositorySignUp;
  AuthSignUpCubit(this.repositorySignUp) : super(SignUpInitial());

  Future<void> signUp(
      {required BuildContext context,
      String? name,
      String? phoneNumber,
      String? email,
      String? phoneCountry,
      String? defaultCountry,
      String? userType}) async {
    try {
      emit(SignUpLoading());
      
      String fullPhoneNumber = phoneNumber!.startsWith("+") ? phoneNumber : "$phoneCountry$phoneNumber";

      await repositorySignUp.verifyPhoneNumber(
        phoneNumber: fullPhoneNumber,
        onCodeSent: (verificationId) {
          emit(SignUpOtpSent(verificationId, {
            'name': name,
            'email': email,
            'phone': phoneNumber,
            'phone_country': phoneCountry,
            'default_country': defaultCountry,
            'user_type': userType ?? "user",
          }));
        },
        onVerificationFailed: (e) {
          emit(SignUpFailure(e.message ?? "Verification failed"));
        },
        onVerificationCompleted: (credential) async {
          // Automatic verification handling
        },
      );
    } catch (err) {
      context.read<SetCountryCubit>().reset();
      emit(SignUpFailure("Something went wrong: $err"));
    }
  }

  void resetState() {
    emit(SignUpInitial());
  }
}
