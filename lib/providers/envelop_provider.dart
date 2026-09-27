import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/transaction_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import '../services/envelope_service.dart';

final envelopeServiceProvider = Provider<EnvelopeService?>((ref) {
  final authState = ref.watch(authStateProvider);

  final user = authState.value;

  if (user == null) return null;
  return EnvelopeService(user.uid);
});

final envelopeStreamProvider = StreamProvider.autoDispose
    .family<EnvelopeModel?, String>((ref, envelopeId) {
      final service = ref.watch(envelopeServiceProvider);
      if (service == null) return Stream.value(null);
      return service.watchEnvelope(envelopeId);
    });

final envelopesStreamProvider = StreamProvider<List<EnvelopeModel>>((ref) {
  final service = ref.watch(envelopeServiceProvider);

  if (service == null) return Stream.value([]);

  return service.getEnvelopes();
});

final transactionsStreamProvider =
    StreamProvider.family<List<TransactionModel>, String>((ref, envelopeId) {
      final service = ref.watch(envelopeServiceProvider);
      if (service == null) return Stream.value([]);

      return FirebaseFirestore.instance
          .collection('users')
          .doc(service.uid)
          .collection('transactions')
          .where('envelopeId', isEqualTo: envelopeId)
          .snapshots()
          .map((snapshot) {
            final list = snapshot.docs
                .map((doc) => TransactionModel.fromMap(doc.data()))
                .toList();
            list.sort((a, b) => b.date.compareTo(a.date));
            return list;
          });
    });

final allTransactionsStreamProvider = StreamProvider<List<TransactionModel>>((
  ref,
) {
  final service = ref.watch(envelopeServiceProvider);
  if (service == null) return Stream.value([]);

  return FirebaseFirestore.instance
      .collection('users')
      .doc(service.uid)
      .collection('transactions')
      .orderBy('timestamp', descending: true)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => TransactionModel.fromMap(doc.data()))
            .toList(),
      );
});
