import 'package:cloud_firestore/cloud_firestore.dart';
// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/product_service.dart';
import 'product_catalogue.dart';

/// Home owns the greeting and the complete catalogue widget subtree.
/// The authenticated host supplies dependencies, not catalogue UI.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.profile,
    required this.repository, required this.onAddToCart});

  final Stream<DocumentSnapshot<Map<String, dynamic>>> profile;
  final ProductRepository repository;
  final Future<void> Function(String) onAddToCart;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1200),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: profile,
              builder: (context, snapshot) {
                final rawName = snapshot.data?.data()?['name'];
                final name = rawName is String ? rawName.trim() : '';
                return Text(
                  name.isEmpty ? 'Hi!' : 'Hi, $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                );
              },
            ),
          ),
          Expanded(child: ProductCatalogue(
            repository: repository, onAddToCart: onAddToCart,
          )),
        ],
      ),
    ),
  );
}
