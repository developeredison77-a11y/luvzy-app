import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/validators.dart';
import '../../../chat/domain/entities/chat_message.dart';
import '../../../chat/data/datasources/local_chat_data_source.dart';
import '../../../calls/data/datasources/local_call_data_source.dart';
import '../../../discovery/domain/entities/person.dart';
import '../../../discovery/data/datasources/local_profile_data_source.dart';
import '../../../wallet/domain/entities/withdrawal_request.dart';
import '../../data/repositories/local_demo_repository.dart';
import '../../domain/entities/demo_state.dart';
import '../../domain/repositories/demo_repository.dart';

final demoRepositoryProvider = Provider<DemoRepository>(
  (ref) => LocalDemoRepository(),
);
final demoControllerProvider = NotifierProvider<DemoController, DemoState>(
  DemoController.new,
);

class DemoController extends Notifier<DemoState> {
  late DemoRepository _repository;

  @override
  DemoState build() {
    _repository = ref.read(demoRepositoryProvider);
    unawaited(_restore());
    return DemoState.initial();
  }

  Future<void> _restore() async {
    final restored = await _repository.load();
    if (restored != null) state = restored;
  }

  void _save() => unawaited(_repository.save(state));

  List<Person> get availablePeople {
    final ids = state.role == DemoRole.boy
        ? const [1, 2, 4, 6, 8]
        : const [3, 5, 7];
    return demoPeople
        .where(
          (person) =>
              ids.contains(person.id) && !state.blocked.contains(person.id),
        )
        .toList();
  }

  void signIn({required DemoRole role, String? contact}) {
    state = state.copyWith(
      signedIn: true,
      role: role,
      contact: contact ?? state.contact,
    );
    _save();
  }

  void register({
    required String name,
    required String contact,
    required String city,
    required int age,
    required DemoRole role,
  }) {
    state = state.copyWith(
      signedIn: true,
      name: name.trim(),
      contact: contact,
      city: city.trim(),
      age: age,
      role: role,
    );
    _save();
  }

  void signOut() {
    state = state.copyWith(signedIn: false);
    _save();
  }

  Future<void> clearLocalData() async {
    await _repository.clear();
    state = DemoState.initial();
  }

  void setRole(DemoRole role) {
    state = state.copyWith(role: role);
    _save();
  }

  void saveProfile({
    required String name,
    required String city,
    required String bio,
    required List<String> interests,
  }) {
    state = state.copyWith(
      name: name.trim(),
      city: city.trim(),
      bio: bio.trim(),
      interests: List.unmodifiable(interests),
    );
    _save();
  }

  void toggleInterest(int id) {
    if (state.role != DemoRole.girl || !const [3, 5, 7].contains(id)) return;
    final next = [...state.sentInterests];
    next.contains(id) ? next.remove(id) : next.add(id);
    state = state.copyWith(sentInterests: List.unmodifiable(next));
    _save();
  }

  bool like(int id) {
    if (state.likes.contains(id)) return state.matches.contains(id);
    final matches = [...state.matches];
    final isMatch = const [1, 3, 5, 7].contains(id);
    if (isMatch && !matches.contains(id)) matches.add(id);
    state = state.copyWith(likes: [...state.likes, id], matches: matches);
    _save();
    return isMatch;
  }

  void pass(int id) {
    if (!state.passes.contains(id)) {
      state = state.copyWith(passes: [...state.passes, id]);
    }
    _save();
  }

  void block(int id) {
    if (!state.blocked.contains(id)) {
      state = state.copyWith(blocked: [...state.blocked, id]);
    }
    _save();
  }

  void report(int id) {
    if (!state.reports.contains(id)) {
      state = state.copyWith(reports: [...state.reports, id]);
    }
    _save();
  }

  void unblock(int id) {
    state = state.copyWith(blocked: [...state.blocked]..remove(id));
    _save();
  }

  void markNotificationsRead() {
    state = state.copyWith(readNotifications: const [1, 2, 3]);
    _save();
  }

  void markNotificationRead(int id) {
    if (state.readNotifications.contains(id)) return;
    state = state.copyWith(readNotifications: [...state.readNotifications, id]);
    _save();
  }

  void toggleSetting(String key) {
    final settings = Map<String, bool>.from(state.settings)
      ..[key] = !(state.settings[key] ?? false);
    state = state.copyWith(settings: settings);
    _save();
  }

  void setSetting(String key, bool value) {
    final settings = Map<String, bool>.from(state.settings)..[key] = value;
    state = state.copyWith(settings: settings);
    _save();
  }

  void sendMessage(int id, String text) {
    final value = text.trim();
    if (value.isEmpty) return;
    final messages = Map<int, List<ChatMessage>>.from(state.messages);
    messages[id] = [
      ...?messages[id],
      ChatMessage(text: value, sentAt: DateTime.now(), isMine: true),
    ];
    state = state.copyWith(messages: messages);
    _save();
  }

  void addDemoReply(int id) {
    final messages = Map<int, List<ChatMessage>>.from(state.messages);
    final thread = [...?messages[id]];
    final reply = sampleChatReplies[thread.length % sampleChatReplies.length];
    thread.add(ChatMessage(text: reply, sentAt: DateTime.now(), isMine: false));
    messages[id] = thread;
    state = state.copyWith(messages: messages);
    _save();
  }

  void addCoins(int amount, double rupees) {
    state = state.copyWith(
      walletCoins: state.walletCoins + amount,
      coinHistory: [
        ...state.coinHistory,
        {
          'coins': amount,
          'rupees': rupees,
          'date': DateTime.now().toIso8601String(),
        },
      ],
    );
    _save();
  }

  bool chargeCallMinute(int rate) {
    if (state.walletCoins < rate) return false;
    state = state.copyWith(walletCoins: state.walletCoins - rate);
    _save();
    return true;
  }

  void setLowBalance() {
    state = state.copyWith(walletCoins: 25);
    _save();
  }

  String withdrawalEligibility() {
    if (state.age < 18) return 'This account must be at least 18 years old.';
    if (state.withdrawalAvailable < 500) {
      return 'At least ₹500 in sample rewards is required.';
    }
    if (state.withdrawals.any(
      (request) => request.status == 'Pending review',
    )) {
      return 'A demo request is already pending review.';
    }
    return '';
  }

  String requestWithdrawal({
    required double amount,
    required String method,
    required bool acknowledged,
  }) {
    final blocked = withdrawalEligibility();
    if (blocked.isNotEmpty) return blocked;
    if (amount < 500 ||
        amount > state.withdrawalAvailable ||
        !isQuarterRupee(amount)) {
      return 'Enter ₹500 to your available rewards in ₹0.25 increments.';
    }
    if (!const ['Demo bank transfer', 'Demo UPI'].contains(method)) {
      return 'Choose a demo withdrawal method.';
    }
    if (!acknowledged) return 'Acknowledge that this is a fictional request.';
    final coins = (amount * 4).round();
    state = state.copyWith(
      rewardCoins: state.rewardCoins - coins,
      withdrawals: [
        ...state.withdrawals,
        WithdrawalRequest(
          amount: amount,
          method: method,
          date: DateTime.now().toIso8601String(),
          status: 'Pending review',
        ),
      ],
    );
    _save();
    return '';
  }

  bool get canCall => state.role == DemoRole.boy;
  int callRate(int personId) => demoCallRates[personId] ?? 75;
  String? validatePhone(String value) => validateIndianPhone(value);
  String? validateName(String value) => validateNameValue(value);
}
