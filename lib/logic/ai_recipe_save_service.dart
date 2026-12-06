import 'package:cloud_firestore/cloud_firestore.dart';

class AiRecipeSaveService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _recipes =>
      _firestore.collection('ai_recipe_suggestions');

  Stream<QuerySnapshot<Map<String, dynamic>>> savedRecipesStream() {
    return _recipes
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots();
  }
}
