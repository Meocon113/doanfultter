import 'package:flutter/material.dart';

class FullPhotoViewerScreen extends StatelessWidget {
  final String photoUrl;
  final String heroTag;

  FullPhotoViewerScreen({required this.photoUrl, required this.heroTag});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      // Dùng ExtendBodyBehindAppBar để ảnh tràn lên cả thanh trạng thái
      extendBodyBehindAppBar: true, 
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: Colors.white, shadows: [Shadow(blurRadius: 10, color: Colors.black)]), 
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: GestureDetector(
        // --- 1. CHẠM VÀO MÀN HÌNH ĐỂ THOÁT ---
        onTap: () => Navigator.pop(context),
        
        child: Container(
          width: double.infinity,
          height: double.infinity,
          color: Colors.transparent, // Đảm bảo toàn bộ vùng đen cũng nhận được sự kiện chạm
          child: Center(
            // --- 2. VUỐT XUỐNG ĐỂ THOÁT (Swipe to dismiss) ---
            child: Dismissible(
              key: Key(heroTag),
              direction: DismissDirection.vertical, // Cho phép vuốt lên hoặc xuống
              onDismissed: (_) => Navigator.pop(context),
              child: Hero(
                tag: heroTag,
                child: Image.network(
                  photoUrl,
                  fit: BoxFit.contain,
                  // Thêm hiệu ứng loading khi ảnh đang tải
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Center(child: CircularProgressIndicator(color: Colors.white));
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}