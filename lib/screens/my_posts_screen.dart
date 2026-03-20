// lib/screens/my_posts_screen.dart
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class MyPostsScreen extends StatefulWidget {
  final String token;
  MyPostsScreen({required this.token});

  @override
  _MyPostsScreenState createState() => _MyPostsScreenState();
}

class _MyPostsScreenState extends State<MyPostsScreen> {
  List posts = [];

  @override
  void initState() {
    super.initState();
    _fetchMyPosts();
  }

  Future<void> _fetchMyPosts() async {
    final response = await http.get(
      Uri.parse("http://localhost:5000/api/restaurants/my"),
      headers: {"Authorization": "Bearer ${widget.token}"},
    );
    if (response.statusCode == 200) {
      setState(() => posts = json.decode(response.body));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Quán ăn của tôi"), backgroundColor: Colors.orange),
      body: ListView.builder(
        itemCount: posts.length,
        itemBuilder: (context, index) {
          final item = posts[index];
          return Card(
            child: ListTile(
              title: Text(item['Name']),
              subtitle: Text("Trạng thái: ${item['ApprovalStatus']}"),
              // Hiển thị màu sắc khác nhau cho trạng thái
              trailing: Icon(
                item['ApprovalStatus'] == 'APPROVED' ? Icons.check_circle : Icons.hourglass_empty,
                color: item['ApprovalStatus'] == 'APPROVED' ? Colors.green : Colors.orange,
              ),
            ),
          );
        },
      ),
    );
  }
}