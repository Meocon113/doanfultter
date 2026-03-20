// lib/screens/restaurant_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart'; // Để mở map
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'full_photo_viewer_screen.dart';

class RestaurantDetailScreen extends StatefulWidget {
  final dynamic restaurant; // Nhận dữ liệu quán từ HomeScreen chuyển qua
  final String token; // Nhận Token để Like/Comment

  RestaurantDetailScreen({required this.restaurant, required this.token});

  @override
  _RestaurantDetailScreenState createState() => _RestaurantDetailScreenState();
}

class _RestaurantDetailScreenState extends State<RestaurantDetailScreen> {
  // Biến lưu số lượng mới nhất để cập nhật ngay trên giao diện
  int _likeCount = 0;
  int _dislikeCount = 0;
  List _comments = []; // Danh sách bình luận
  bool _isLoadingComments = true;
  final _commentController = TextEditingController();
  List<File> _selectedMedia = []; // Lưu danh sách file đã chọn
  final ImagePicker _picker = ImagePicker();
  bool _isSubmitting = false; // Trạng thái đang gửi
  bool _isFavorite = false; // Biến cờ hiệu Toggle Favorites

  @override
  void initState() {
    super.initState();
    // 1. Lấy số lượng Like ban đầu từ dữ liệu HomeScreen
    _likeCount = widget.restaurant['LikeCount'] ?? 0;
    _dislikeCount = widget.restaurant['DislikeCount'] ?? 0;
    // 2. Lấy danh sách bình luận mới nhất
    _fetchComments();
  }

  // --- 4. HÀM LẤY BÌNH LUẬN (Aggregation API) ---
  Future<void> _fetchComments() async {
    final response = await http.get(
      Uri.parse("http://localhost:5000/api/restaurants/${widget.restaurant['RestaurantID']}/comments"),
    );
    if (response.statusCode == 200) {
      setState(() {
        _comments = json.decode(response.body);
        _isLoadingComments = false;
      });
    }
  }

  // --- HÀM TOGGLE FAVORITE ---
  Future<void> _toggleFavorite() async {
    try {
      final response = await http.post(
        Uri.parse("http://localhost:5000/api/favorites/toggle"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer ${widget.token}",
        },
        body: json.encode({"restaurantId": widget.restaurant['RestaurantID']}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _isFavorite = data['isFavorite'];
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message'])));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Lỗi kết nối mạng khi lưu danh sách.")));
    }
  }

  // --- HÀM BÁO CÁO NỘI DUNG (Report API) ---
  Future<void> _sendReport(int targetId, String targetType, String reason) async {
    try {
      final response = await http.post(
        Uri.parse("http://localhost:5000/api/reports"),
        headers: {"Content-Type": "application/json", "Authorization": "Bearer ${widget.token}"},
        body: json.encode({"targetId": targetId, "targetType": targetType, "reason": reason, "description": ""}),
      );
      if (response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Báo cáo thành công!")));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Lỗi gửi báo cáo.")));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Lỗi kết nối.")));
    }
  }

  void _showReportDialog(int targetId, String targetType) {
    String selectedReason = 'Spam';
    final reasons = ['Spam', 'Nội dung nhạy cảm', 'Lừa đảo', 'Ngôn từ thù ghét', 'Khác'];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text("Báo cáo nội dung này?"),
            content: DropdownButtonFormField<String>(
              value: selectedReason,
              items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (val) => setDialogState(() => selectedReason = val!),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: Text("HỦY")),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  await _sendReport(targetId, targetType, selectedReason);
                  Navigator.pop(context);
                },
                child: Text("GỬI BÁO CÁO"),
              ),
            ],
          );
        }
      ),
    );
  }

  // --- 2. HÀM XỬ LÝ LIKE/DISLIKE (Logic Thả tim) ---
  Future<void> _handleVote(String voteType) async {
    try {
      final response = await http.post(
        Uri.parse("http://localhost:5000/api/restaurants/${widget.restaurant['RestaurantID']}/vote"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer ${widget.token}", // BẮT BUỘC gửi Token
        },
        body: json.encode({"voteType": voteType}),
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200) {
        // Vote thành công, gọi lại API Aggregate (sửa ở Bước 4) để cập nhật số lượng
        _fetchUpdatedCounts();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message'])));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message'] ?? "Lỗi vote!")));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Lỗi kết nối!")));
    }
  }

  // Hàm bổ trợ: Lấy lại số lượng Like mới nhất từ Server
  Future<void> _fetchUpdatedCounts() async {
    final response = await http.get(
      Uri.parse("http://localhost:5000/api/restaurants/${widget.restaurant['RestaurantID']}"),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      setState(() {
        _likeCount = data['LikeCount'];
        _dislikeCount = data['DislikeCount'];
      });
    }
  }

  // Hàm chọn Ảnh/Video đính kèm
  Future<void> _pickMedia() async {
    final List<XFile>? images = await _picker.pickMultiImage(); // Chọn nhiều ảnh
    if (images != null) {
      setState(() {
        _selectedMedia.addAll(images.map((e) => File(e.path)).toList());
      });
    }
  }

  // --- 3. HÀM GỬI BÌNH LUẬN (Logic Bình luận) ---
  Future<void> _handleComment() async {
    if (_commentController.text.isEmpty && _selectedMedia.isEmpty) return;
    
    setState(() => _isSubmitting = true);
    var request = http.MultipartRequest(
      'POST', 
      Uri.parse("http://localhost:5000/api/restaurants/${widget.restaurant['RestaurantID']}/comments")
    );

    request.headers['Authorization'] = "Bearer ${widget.token}";
    request.fields['text'] = _commentController.text;

    // Thêm các file đã chọn
    for (var file in _selectedMedia) {
      request.files.add(await http.MultipartFile.fromPath('media', file.path));
    }

    try {
      var response = await request.send();
      if (response.statusCode == 201) {
        setState(() {
          _commentController.clear();
          _selectedMedia.clear();
        });
        _fetchComments(); // Tải lại danh sách
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Đã gửi bình luận!")));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Lỗi khi gửi bình luận!")));
      }
    } catch (e) {
      print(e);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Lỗi kết nối!")));
    } finally {
      // Dù thành công hay thất bại cũng tắt trạng thái đang gửi
      setState(() => _isSubmitting = false);
    }
  }

  // Hàm mở map (giữ nguyên logic cũ)
  Future<void> _openMap() async {
    double lat = double.parse(widget.restaurant['Latitude'].toString());
    double lng = double.parse(widget.restaurant['Longitude'].toString());
    final Uri url = Uri.parse("https://www.google.com/maps/search/?api=1&query=$lat,$lng");
    if (!await launchUrl(url)) throw 'Could not launch $url';
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.restaurant;

    return Scaffold(
      appBar: AppBar(
        title: Text(item['Name']), 
        backgroundColor: Colors.orange,
        actions: [
          // NÚT LƯU QUÁN ĂN (FAVORITE / BOOKMARK)
          IconButton(
            icon: Icon(
              _isFavorite ? Icons.bookmark : Icons.bookmark_border,
              // Vì nền AppBar màu cam, nên mình dùng màu trắng cho thân thiện
              color: _isFavorite ? Colors.white : Colors.white70, 
            ),
            tooltip: 'Lưu quán này',
            onPressed: _toggleFavorite,
          ),
          // NÚT BÁO CÁO
          IconButton(
            icon: Icon(Icons.report_problem),
            tooltip: 'Báo cáo sai phạm',
            onPressed: () => _showReportDialog(item['RestaurantID'], 'RESTAURANT'),
          ),
        ],
      ),
      body: SingleChildScrollView( // Cho phép cuộn
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Ảnh quán ăn (khổ lớn)
            Container(
              height: 250,
              width: double.infinity,
              color: Colors.orange.shade50,
              child: item['ImageUrl'] != null
                  ? Image.network("http://localhost:5000/uploads/${item['ImageUrl']}", fit: BoxFit.cover)
                  : Icon(Icons.restaurant, size: 100, color: Colors.orange),
            ),
            Padding(
              padding: EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item['Name'].toString().toUpperCase(), style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  Text("Chia sẻ bởi: ${item['AuthorName'] ?? 'Ẩn danh'}", style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey)),
                  SizedBox(height: 10),
                  
                  // Ô địa chỉ (mở map)
                  InkWell(
                    onTap: _openMap,
                    child: Row(
                      children: [
                        Icon(Icons.location_on, color: Colors.blue, size: 18),
                        SizedBox(width: 5),
                        Expanded(child: Text(item['Address'], style: TextStyle(color: Colors.blue, decoration: TextDecoration.underline))),
                      ],
                    ),
                  ),
                  SizedBox(height: 20),
                  Divider(),

                  // --- 2. CỤM NÚT LIKE/DISLIKE (Giao diện) ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildVoteButton(Icons.thumb_up_alt_outlined, Icons.thumb_up, Colors.green, "LIKE"),
                      _buildVoteButton(Icons.thumb_down_alt_outlined, Icons.thumb_down, Colors.red, "DISLIKE"),
                    ],
                  ),
                  Divider(),
                  SizedBox(height: 10),

                  // --- 3 & 4. PHẦN BÌNH LUẬN (Giao diện) ---
                  Text("Bình luận (${_comments.length})", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 10),

                  // Gửi bình luận
                  Column(
                    children: [
                      // 1. Phần hiển thị ảnh nháp (Preview) trước khi gửi
                      if (_selectedMedia.isNotEmpty)
                        Container(
                          height: 100, // Tăng chiều cao một chút để chứa bóng đổ
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _selectedMedia.length,
                            itemBuilder: (context, index) {
                              return Stack(
                                children: [
                                  // --- PHẦN MỚI: CONTAINER TẠO BÓNG ĐỔ & BO GÓC ---
                                  Container(
                                    margin: EdgeInsets.only(right: 15, bottom: 5), // Thêm lề dưới cho bóng đổ
                                    width: 90, // Kích thước lớn hơn một chút
                                    height: 90,
                                    decoration: BoxDecoration(
                                      // a. Bo góc cho Container chính
                                      borderRadius: BorderRadius.circular(15), 
                                      color: Colors.white, // Cần màu nền để bóng đổ hiện rõ
                                      // b. Thêm bóng đổ (Soft shadow)
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.1), // Màu bóng (trong suốt nhẹ)
                                          blurRadius: 10, // Độ mờ của bóng
                                          spreadRadius: 2, // Độ lan của bóng
                                          offset: Offset(0, 5), // Vị trí bóng (dưới 5px)
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      // c. Bo góc cho hình ảnh bên trong (Phải trùng với R của Container)
                                      borderRadius: BorderRadius.circular(15),
                                      child: Image.file(
                                        _selectedMedia[index],
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  
                                  // Nút X để xóa ảnh nháp (giữ nguyên logic cũ nhưng chỉnh vị trí)
                                  Positioned(
                                    right: 10,
                                    top: -5,
                                    child: GestureDetector(
                                      onTap: () => setState(() => _selectedMedia.removeAt(index)),
                                      child: CircleAvatar(radius: 12, backgroundColor: Colors.red, child: Icon(Icons.close, size: 14, color: Colors.white)),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      
                      SizedBox(height: 10),

                      // 2. Ô nhập bình luận + Nút Máy ảnh + Nút Gửi
                      Row(
                        children: [
                          IconButton(
                            icon: Icon(Icons.camera_alt, color: Colors.orange),
                            onPressed: _pickMedia, // Hàm này gọi thư viện pickMultiImage
                          ),
                          Expanded(
                            child: TextField(
                              controller: _commentController,
                              decoration: InputDecoration(
                                hintText: "Viết bình luận của bạn...",
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          SizedBox(width: 10),
                          IconButton(
                            onPressed: _handleComment, // Gửi kèm file
                            icon: _isSubmitting ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(Icons.send, color: Colors.orange),
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 15),

                  // Danh sách bình luận
                  _isLoadingComments
                      ? Center(child: CircularProgressIndicator())
                      : ListView.separated(
                          shrinkWrap: true, // Quan trọng: Để lồng trong SingleChildScrollView
                          physics: NeverScrollableScrollPhysics(), // Quan trọng: ListView không tự cuộn
                          itemCount: _comments.length,
                          separatorBuilder: (context, index) => Divider(),
                          itemBuilder: (context, index) {
                            final comment = _comments[index];
                            final List mediaFiles = comment['Media'] ?? []; // Lấy danh sách media của bình luận

                            return Container(
                              padding: EdgeInsets.symmetric(vertical: 10, horizontal: 15),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // 1. Tên người đăng và Ngày tháng
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.account_circle, color: Colors.grey, size: 24),
                                          SizedBox(width: 8),
                                          Text(comment['AuthorName'], style: TextStyle(fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          Text(
                                            comment['CreatedAt'].toString().substring(0, 10), 
                                            style: TextStyle(fontSize: 10, color: Colors.grey)
                                          ),
                                          SizedBox(width: 8),
                                          InkWell(
                                            onTap: () => _showReportDialog(comment['CommentID'], 'COMMENT'),
                                            child: Icon(Icons.warning_amber_rounded, size: 16, color: Colors.red.shade300),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 10),

                                  // 2. Nội dung chữ của bình luận
                                  Text(comment['CommentText'], style: TextStyle(fontSize: 14)),
                                  SizedBox(height: 10),

                                  // --- 3. PHẦN MỚI: GRIDVIEW HIỂN THỊ HÌNH ẢNH/VIDEO ---
                                  if (mediaFiles.isNotEmpty) ...[
                                    SizedBox(
                                      // Cố định chiều cao của GridView để lồng vào ListView
                                      height: (mediaFiles.length <= 2) ? 100 : 200, 
                                      child: GridView.builder(
                                        shrinkWrap: true, // Quan trọng: Để lồng trong SingleChildScrollView
                                        physics: NeverScrollableScrollPhysics(), // Quan trọng: GridView không tự cuộn
                                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 3, // 3 ảnh trên 1 hàng
                                          crossAxisSpacing: 5,
                                          mainAxisSpacing: 5,
                                          childAspectRatio: 1.0, // Ảnh vuông
                                        ),
                                        itemCount: mediaFiles.length,
                                        itemBuilder: (context, mediaIndex) {
                                          final media = mediaFiles[mediaIndex];
                                          final String imageUrl = "http://localhost:5000/uploads/comments/${media['url']}";

                                          // --- PHẦN MỚI: GẮN SỰ KIỆN NHẤN (TAP) VỚI HERO ---
                                          return GestureDetector(
                                            onTap: () {
                                              if (media['type'] == 'IMAGE') { // Chỉ phóng to nếu là ảnh
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (context) => FullPhotoViewerScreen(
                                                      photoUrl: imageUrl,
                                                      // Dùng url làm Tag duy nhất vì Backend không cấp MediaID
                                                      heroTag: media['url'].toString(),
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                            child: Hero(
                                              // b. Đặt tag duy nhất cho ảnh nhỏ
                                              tag: media['url'].toString(),
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(8),
                                                child: media['type'] == 'IMAGE'
                                                    ? Image.network(
                                                        imageUrl,
                                                        fit: BoxFit.cover,
                                                        errorBuilder: (context, error, stackTrace) => Container(color: Colors.grey.shade200, child: Icon(Icons.image_not_supported)),
                                                      )
                                                    : Container(
                                                        color: Colors.black,
                                                        child: Icon(Icons.play_circle_filled, color: Colors.white, size: 30),
                                                      ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    SizedBox(height: 10),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Widget hỗ trợ tạo nút Like/Dislike nhanh
  Widget _buildVoteButton(IconData iconOutlined, IconData iconFilled, Color color, String voteType) {
    int count = voteType == "LIKE" ? _likeCount : _dislikeCount;
    return InkWell(
      onTap: () => _handleVote(voteType),
      child: Column(
        children: [
          Icon(iconOutlined, size: 28, color: color), // Ta có thể đổi sang Filled nếu user đã vote (cần API hỗ trợ)
          SizedBox(height: 3),
          Text(count.toString(), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}