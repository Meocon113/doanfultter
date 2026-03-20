require('dotenv').config();
const express = require('express');
const sql = require('mssql');
const cors = require('cors');
const { body, validationResult } = require('express-validator');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const multer = require('multer'); // Thư viện xử lý file
const path = require('path');
const fs = require('fs');

const JWT_SECRET = 'HUTECH_CYBER_SECURITY_KEY';

const app = express();

// --- Middleware ---
app.use(cors());
app.use(express.json());

// --- Bước 1.3: Cấu hình lưu trữ ảnh (Multer) ---
const storage = multer.diskStorage({
    destination: (req, file, cb) => {
        const uploadDir = 'uploads/';
        // Tự động tạo thư mục uploads nếu chưa có
        if (!fs.existsSync(uploadDir)) {
            fs.mkdirSync(uploadDir);
        }
        cb(null, uploadDir);
    },
    filename: (req, file, cb) => {
        // Đặt tên file: Thời_gian_hiện_tại-tên_gốc.ext
        cb(null, Date.now() + '-' + file.originalname);
    }
});

const upload = multer({
    storage: storage,
    limits: { fileSize: 5 * 1024 * 1024 } // Giới hạn 5MB cho an toàn
});

// Cho phép truy cập ảnh công khai qua URL (Ví dụ: http://localhost:5000/uploads/ten-anh.jpg)
app.use('/uploads', express.static('uploads'));

// Cấu hình lưu trữ cho Bình luận
const commentStorage = multer.diskStorage({
    destination: (req, file, cb) => {
        const dir = 'uploads/comments/';
        if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
        cb(null, dir);
    },
    filename: (req, file, cb) => {
        cb(null, 'comment-' + Date.now() + '-' + file.originalname);
    }
});
const uploadComment = multer({ 
    storage: commentStorage,
    limits: { fileSize: 20 * 1024 * 1024 } // Cho phép 20MB vì có Video
});

// Công khai thư mục ảnh bình luận
app.use('/uploads/comments', express.static('uploads/comments'));

// --- Cấu hình Database ---
const dbConfig = {
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    server: process.env.DB_SERVER,
    database: process.env.DB_NAME,
    options: {
        encrypt: false,
        trustServerCertificate: true
    }
};

// --- Kết nối SQL Server ---
sql.connect(dbConfig)
    .then(pool => {
        console.log('✅ Đã kết nối thành công với SQL Server database: reviewQA!');
    })
    .catch(err => {
        console.error('❌ Lỗi kết nối Database:', err);
    });

// --- Middleware xác thực Token ---
const authenticateToken = (req, res, next) => {
    const authHeader = req.headers['authorization'];
    const token = authHeader && authHeader.split(' ')[1];

    if (!token) return res.status(401).json({ message: 'Bạn cần đăng nhập để thực hiện' });

    jwt.verify(token, JWT_SECRET, (err, user) => {
        if (err) return res.status(403).json({ message: 'Token không hợp lệ hoặc đã hết hạn' });
        req.user = user;
        next();
    });
};

// --- API: Đăng nhập ---
app.post('/api/auth/login', async (req, res) => {
    const { email, password } = req.body;
    try {
        const request = new sql.Request();
        request.input('email', sql.NVarChar, email);
        const result = await request.query("SELECT * FROM Users WHERE Email = @email");
        const user = result.recordset[0];

        if (!user) return res.status(400).json({ message: 'Email không tồn tại' });

        // So khớp mật khẩu bằng bcrypt
        const isMatch = await bcrypt.compare(password, user.PasswordHash);
        if (!isMatch) {
            return res.status(400).json({ message: 'Mật khẩu không đúng' });
        }

        const token = jwt.sign({ userId: user.UserID, role: user.Role }, JWT_SECRET, { expiresIn: '1d' });
        res.json({
            message: 'Đăng nhập thành công',
            token: token,
            user: { fullName: user.FullName, role: user.Role }
        });
    } catch (err) {
        res.status(500).json({ message: 'Lỗi server' });
    }
});

// --- API: Đăng ký ---
app.post('/api/auth/register', async (req, res) => {
    const { email, password, fullName } = req.body;
    try {
        // 1. Tạo "muối" (salt) và băm mật khẩu
        const salt = await bcrypt.genSalt(10);
        const hashedPw = await bcrypt.hash(password, salt);

        const request = new sql.Request();
        request.input('email', sql.NVarChar, email);
        request.input('pw', sql.NVarChar, hashedPw); // Lưu chuỗi đã băm
        request.input('name', sql.NVarChar, fullName);
        request.input('role', sql.NVarChar, 'USER');

        await request.query("INSERT INTO Users (Email, PasswordHash, FullName, Role) VALUES (@email, @pw, @name, @role)");
        res.status(201).json({ message: 'Đăng ký thành công!' });
    } catch (err) {
        res.status(500).json({ message: 'Lỗi đăng ký' });
    }
});

// --- API: Lấy danh sách quán có Tìm kiếm và Lọc ---
app.get('/api/restaurants', async (req, res) => {
    // Lấy các tham số: q (tên quán), sort (kiểu sắp xếp)
    const { q, sort } = req.query; 

    try {
        const request = new sql.Request();
        let query = `
            SELECT 
                R.*, U.FullName as AuthorName,
                (SELECT COUNT(*) FROM RestaurantVotes WHERE RestaurantID = R.RestaurantID AND VoteType = 'LIKE') as LikeCount,
                (SELECT COUNT(*) FROM RestaurantVotes WHERE RestaurantID = R.RestaurantID AND VoteType = 'DISLIKE') as DislikeCount,
                (SELECT COUNT(*) FROM Comments WHERE RestaurantID = R.RestaurantID) as CommentCount
            FROM Restaurants R
            LEFT JOIN Users U ON R.CreatedBy = U.UserID
            WHERE R.ApprovalStatus = 'APPROVED'
        `;

        // 1. Xử lý TÌM KIẾM (Nếu có truyền q)
        if (q) {
            request.input('search', sql.NVarChar, `%${q}%`);
            query += ` AND (R.Name LIKE @search OR R.Address LIKE @search)`;
        }

        // 2. Xử lý LỌC/SẮP XẾP
        if (sort === 'popular') {
            query += ` ORDER BY LikeCount DESC`; // Nhiều Like nhất lên đầu
        } else if (sort === 'newest') {
            query += ` ORDER BY R.CreatedAt DESC`; // Mới nhất lên đầu
        } else {
            query += ` ORDER BY R.CreatedAt DESC`; // Mặc định là mới nhất
        }

        const result = await request.query(query);
        res.json(result.recordset);
    } catch (err) {
        res.status(500).send("Lỗi Server khi tìm kiếm");
    }
});

// --- API 2: My Posts (Trang cá nhân) ---
// Lấy TẤT CẢ quán của chính người đang đăng nhập (dựa vào Token)
app.get('/api/restaurants/my', authenticateToken, async (req, res) => {
    try {
        const userId = req.user.userId; // Lấy ID từ Token đã giải mã
        const request = new sql.Request();
        request.input('userId', sql.Int, userId);

        const query = `
            SELECT R.*, U.FullName as AuthorName 
            FROM Restaurants R
            LEFT JOIN Users U ON R.CreatedBy = U.UserID
            WHERE R.CreatedBy = @userId -- Lọc theo ID người dùng
            ORDER BY R.CreatedAt DESC
        `;
        const result = await request.query(query);
        res.json(result.recordset);
    } catch (err) {
        res.status(500).send("Lỗi lấy bài viết cá nhân");
    }
});

// --- Bước 1.4: Cập nhật API Thêm quán ăn (POST) có nhận ảnh ---
app.post('/api/restaurants',
    upload.single('image'), // Nhận file ảnh từ field có tên 'image'
    [
        body('name').notEmpty().withMessage('Tên quán ăn không được để trống').trim().escape(),
        body('address').notEmpty().withMessage('Địa chỉ không được để trống').trim().escape(),
        body('latitude').isFloat().withMessage('Vĩ độ phải là số'),
        body('longitude').isFloat().withMessage('Kinh độ phải là số')
    ],
    async (req, res) => {
        const errors = validationResult(req);
        if (!errors.isEmpty()) {
            return res.status(400).json({ errors: errors.array() });
        }

        const { name, address, latitude, longitude } = req.body;
        const createdBy = 1; // Tạm thời để ID 1, sau này có thể lấy từ req.user.userId
        const imageUrl = req.file ? req.file.filename : null; // Lưu tên file nếu có

        try {
            const request = new sql.Request();
            const query = `
                INSERT INTO Restaurants (Name, Address, Latitude, Longitude, CreatedBy, ImageUrl)
                VALUES (@name, @address, @lat, @lng, @createdBy, @img)
            `;
            request.input('name', sql.NVarChar, name);
            request.input('address', sql.NVarChar, address);
            request.input('lat', sql.Decimal(9, 6), latitude);
            request.input('lng', sql.Decimal(9, 6), longitude);
            request.input('createdBy', sql.Int, createdBy);
            request.input('img', sql.NVarChar, imageUrl);

            await request.query(query);
            res.status(201).json({
                message: 'Thêm quán ăn thành công, chờ duyệt!',
                imageUrl: imageUrl
            });
        } catch (err) {
            console.error(err);
            res.status(500).json({ message: 'Lỗi server khi lưu dữ liệu' });
        }
    }
);

// --- API: Tìm kiếm ---
app.get('/api/restaurants/search', async (req, res) => {
    const { q } = req.query;
    try {
        const request = new sql.Request();
        request.input('query', sql.NVarChar, `%${q}%`);
        const result = await request.query(`
            SELECT * FROM Restaurants 
            WHERE Name LIKE @query OR Address LIKE @query
            ORDER BY CreatedAt DESC
        `);
        res.json(result.recordset);
    } catch (err) {
        res.status(500).json({ message: 'Lỗi tìm kiếm' });
    }
});

// --- API: Duyệt quán ---
app.patch('/api/restaurants/:id/status', authenticateToken, async (req, res) => {
    if (req.user.role !== 'ADMIN') {
        return res.status(403).json({ message: 'Bạn không có quyền quản trị' });
    }
    const { id } = req.params;
    const { status } = req.body;
    try {
        const request = new sql.Request();
        const query = "UPDATE Restaurants SET ApprovalStatus = @status WHERE RestaurantID = @id";
        request.input('status', sql.NVarChar, status);
        request.input('id', sql.Int, id);
        await request.query(query);
        res.json({ message: `Đã cập nhật trạng thái thành: ${status}` });
    } catch (err) {
        res.status(500).json({ message: 'Lỗi server khi cập nhật' });
    }
});

// --- API: Xóa quán ---
app.delete('/api/restaurants/:id', authenticateToken, async (req, res) => {
    if (req.user.role !== 'ADMIN') {
        return res.status(403).json({ message: 'Bạn không có quyền thực hiện hành động này' });
    }
    const { id } = req.params;
    try {
        const request = new sql.Request();
        // Xử lý logic xóa ảnh trong thư mục uploads trước khi xóa DB (Nếu muốn tối ưu)
        await request.input('id', sql.Int, id).query("DELETE FROM Restaurants WHERE RestaurantID = @id");
        res.json({ message: 'Đã xóa quán ăn thành công' });
    } catch (err) {
        res.status(500).json({ message: 'Lỗi server khi xóa' });
    }
});

// --- API: Gửi Like/Dislike (Cần bảo mật bằng Token) ---
app.post('/api/restaurants/:id/vote', authenticateToken, async (req, res) => {
    const { id } = req.params;
    const { voteType } = req.body; // 'LIKE' hoặc 'DISLIKE'
    const userId = req.user.userId;

    try {
        const request = new sql.Request();
        request.input('rid', sql.Int, id);
        request.input('uid', sql.Int, userId);
        request.input('type', sql.NVarChar, voteType);

        // Sử dụng câu lệnh MERGE (UPSERT) để thêm mới hoặc cập nhật nếu đã tồn tại
        const query = `
            MERGE RestaurantVotes AS target
            USING (SELECT @rid, @uid) AS source (RestaurantID, UserID)
            ON (target.RestaurantID = source.RestaurantID AND target.UserID = source.UserID)
            WHEN MATCHED THEN
                UPDATE SET VoteType = @type, CreatedAt = GETDATE()
            WHEN NOT MATCHED THEN
                INSERT (RestaurantID, UserID, VoteType)
                VALUES (@rid, @uid, @type);
        `;
        await request.query(query);
        res.json({ message: 'Đã ghi nhận vote của bạn!' });
    } catch (err) {
        res.status(500).send("Lỗi server khi vote");
    }
});

// --- API: Lấy số lượng Like/Dislike của quán ---
app.get('/api/restaurants/:id/votes', async (req, res) => {
    const { id } = req.params;
    
    try {
        const request = new sql.Request();
        request.input('rid', sql.Int, id);
        
        const query = `
            SELECT 
                SUM(CASE WHEN VoteType = 'LIKE' THEN 1 ELSE 0 END) as Likes,
                SUM(CASE WHEN VoteType = 'DISLIKE' THEN 1 ELSE 0 END) as Dislikes
            FROM RestaurantVotes
            WHERE RestaurantID = @rid
        `;
        
        const result = await request.query(query);
        const votes = result.recordset[0];
        
        res.json({
            likes: votes.Likes || 0,
            dislikes: votes.Dislikes || 0
        });
    } catch (err) {
        res.status(500).send("Lỗi lấy số lượng vote");
    }
});

// --- API: Lấy danh sách bình luận (Nâng cấp Aggregation lấy kèm Media) ---
app.get('/api/restaurants/:id/comments', async (req, res) => {
    const { id } = req.params;
    try {
        const request = new sql.Request();
        request.input('rid', sql.Int, id);
        
        // Câu lệnh SQL nâng cấp: Lấy bình luận và danh sách ảnh/video (JOIN)
        const query = `
            SELECT 
                C.*, U.FullName as AuthorName,
                -- 1. Lấy tất cả media của bình luận, nối thành chuỗi cách nhau bởi dấu phẩy
                -- Ví dụ: 'comment-1.jpg,comment-2.mp4'
                (SELECT STRING_AGG(CONCAT(FileUrl, '|', MediaType), ',') 
                 FROM CommentMedia WHERE CommentID = C.CommentID) as MediaList
            FROM Comments C
            JOIN Users U ON C.UserID = U.UserID
            WHERE C.RestaurantID = @rid
            ORDER BY C.CreatedAt DESC
        `;
        
        const result = await request.query(query);
        
        // 2. Xử lý chuỗi MediaList thành một danh sách (Array) các Object
        const commentsWithMedia = result.recordset.map(comment => {
            let mediaFiles = [];
            if (comment.MediaList) {
                mediaFiles = comment.MediaList.split(',').map(item => {
                    const [url, type] = item.split('|');
                    return { url, type };
                });
            }
            return { ...comment, Media: mediaFiles }; // Thêm field Media vào kết quả
        });

        res.json(commentsWithMedia);
    } catch (err) {
        res.status(500).send("Lỗi server khi lấy bình luận");
    }
});

// --- API: Gửi bình luận mới (Cần Token) ---
app.post('/api/restaurants/:id/comments', 
    authenticateToken, 
    uploadComment.array('media', 5), // Cho phép tối đa 5 file (ảnh/video)
    async (req, res) => {
        const { id } = req.params;
        const { text } = req.body;
        const userId = req.user.userId;
        const files = req.files;

        try {
            const pool = await sql.connect(dbConfig);
            const transaction = new sql.Transaction(pool);
            await transaction.begin();

            try {
                // 1. Lưu bình luận chữ
                const commentRes = await transaction.request()
                    .input('rid', sql.Int, id)
                    .input('uid', sql.Int, userId)
                    .input('text', sql.NVarChar, text)
                    .query(`INSERT INTO Comments (RestaurantID, UserID, CommentText) 
                            OUTPUT INSERTED.CommentID 
                            VALUES (@rid, @uid, @text)`);
                
                const commentId = commentRes.recordset[0].CommentID;

                // 2. Lưu danh sách file ảnh/video
                if (files && files.length > 0) {
                    for (let file of files) {
                        const type = file.mimetype.startsWith('video') ? 'VIDEO' : 'IMAGE';
                        await transaction.request()
                            .input('cid', sql.Int, commentId)
                            .input('url', sql.NVarChar, file.filename)
                            .input('type', sql.NVarChar, type)
                            .query(`INSERT INTO CommentMedia (CommentID, FileUrl, MediaType) 
                                    VALUES (@cid, @url, @type)`);
                    }
                }

                await transaction.commit();
                res.status(201).json({ message: 'Đã đăng bình luận kèm đa phương tiện!' });
            } catch (err) {
                await transaction.rollback();
                throw err;
            }
        } catch (err) {
            res.status(500).send("Lỗi server khi đăng bình luận");
        }
    }
);

// --- API: Gửi báo cáo nội dung ---
app.post('/api/reports', authenticateToken, async (req, res) => {
    const { targetId, targetType, reason, description } = req.body;
    const reporterId = req.user.userId; // Lấy từ Token để đảm bảo chính chủ

    try {
        const request = new sql.Request();
        request.input('tid', sql.Int, targetId);
        request.input('ttype', sql.NVarChar, targetType);
        request.input('rid', sql.Int, reporterId);
        request.input('reason', sql.NVarChar, reason);
        request.input('desc', sql.NVarChar, description || "");

        await request.query(`
            INSERT INTO Reports (TargetID, TargetType, ReporterID, Reason, Description)
            VALUES (@tid, @ttype, @rid, @reason, @desc)
        `);

        // GÓC BẢO MẬT: Tự động ẩn nếu bị báo cáo quá nhiều (ví dụ > 5 lần)
        const checkQuery = await request.query(`
            SELECT COUNT(*) as ReportCount FROM Reports 
            WHERE TargetID = @tid AND TargetType = @ttype AND Status = 'PENDING'
        `);
        
        if (checkQuery.recordset[0].ReportCount >= 5) {
            if (targetType === 'RESTAURANT') {
                await request.query(`UPDATE Restaurants SET ApprovalStatus = 'PENDING' WHERE RestaurantID = @tid`);
            }
            // Bạn có thể làm tương tự cho Comment
        }

        res.status(201).json({ message: "Cảm ơn bạn! Báo cáo đã được gửi tới Quản trị viên." });
    } catch (err) {
        res.status(500).send("Lỗi hệ thống khi gửi báo cáo");
    }
});

// --- API: Toggle Yêu Thích Quán Ăn ---
app.post('/api/favorites/toggle', authenticateToken, async (req, res) => {
    const { restaurantId } = req.body;
    const userId = req.user.userId;

    try {
        const request = new sql.Request();
        request.input('uid', sql.Int, userId);
        request.input('rid', sql.Int, restaurantId);

        const check = await request.query(`
            SELECT * FROM Favorites WHERE UserID = @uid AND RestaurantID = @rid
        `);

        if (check.recordset.length > 0) {
            await request.query(`DELETE FROM Favorites WHERE UserID = @uid AND RestaurantID = @rid`);
            res.json({ isFavorite: false, message: "Đã xóa khỏi danh sách yêu thích" });
        } else {
            await request.query(`INSERT INTO Favorites (UserID, RestaurantID) VALUES (@uid, @rid)`);
            res.json({ isFavorite: true, message: "Đã thêm vào danh sách yêu thích" });
        }
    } catch (err) {
        res.status(500).send("Lỗi xử lý danh sách yêu thích");
    }
});

// --- API: Lấy danh sách quán ăn đã yêu thích ---
app.get('/api/favorites', authenticateToken, async (req, res) => {
    const userId = req.user.userId;

    try {
        const request = new sql.Request();
        request.input('uid', sql.Int, userId);
        
        const query = `
            SELECT R.*, U.FullName as AuthorName
            FROM Restaurants R
            JOIN Favorites F ON R.RestaurantID = F.RestaurantID
            LEFT JOIN Users U ON R.CreatedBy = U.UserID
            WHERE F.UserID = @uid
            ORDER BY F.CreatedAt DESC
        `;
        const result = await request.query(query);
        res.json(result.recordset);
    } catch (err) {
        res.status(500).send("Lỗi lấy danh sách yêu thích");
    }
});

// --- Khởi động Server ---
const PORT = process.env.PORT || 5000;
app.listen(PORT, () => {
    console.log(`🚀 Server đang chạy tại http://localhost:${PORT}`);
});