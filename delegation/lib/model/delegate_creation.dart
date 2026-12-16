import 'package:equatable/equatable.dart';

class DelegateCreation with EquatableMixin {
  final String username;
  final bool sendAs;

  DelegateCreation({required this.username, this.sendAs = true});

  // Left out when true, so servers without `sendAsSupported` get the request they know.
  Map<String, dynamic> toJson() => {'username': username, if (!sendAs) 'sendAs': false};

  @override
  List<Object?> get props => [username, sendAs];
}
