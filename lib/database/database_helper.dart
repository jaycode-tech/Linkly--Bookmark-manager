import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/bookmark.dart';
import '../models/folder.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('linkly.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 4,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT NOT NULL';
    const textTypeNullable = 'TEXT';
    const integerTypeNullable = 'INTEGER';

    await db.execute('''
CREATE TABLE folders (
  id $idType,
  name $textType,
  parent_id $integerTypeNullable,
  created_at $textType,
  last_modified $textType,
  FOREIGN KEY (parent_id) REFERENCES folders (id) ON DELETE CASCADE
  )
''');

    await db.execute('''
CREATE TABLE bookmarks (
  id $idType,
  url $textType,
  title $textType,
  description $textTypeNullable,
  image_url $textTypeNullable,
  folder_id $integerTypeNullable,
  created_at $textType,
  last_modified $textType,
  tags $textTypeNullable,
  FOREIGN KEY (folder_id) REFERENCES folders (id) ON DELETE SET NULL
  )
''');
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE bookmarks ADD COLUMN tags TEXT');
    }
    if (oldVersion < 3) {
      await db.execute(
        'ALTER TABLE folders ADD COLUMN parent_id INTEGER REFERENCES folders(id) ON DELETE CASCADE',
      );
    }
    if (oldVersion < 4) {
      // Remove the seeded 'Uncategorized' folder — bookmarks with no folder
      // are shown under the 'Unsorted' virtual section in the home screen.
      final uncategorized = await db.query(
        'folders',
        where: 'name = ? AND parent_id IS NULL',
        whereArgs: ['Uncategorized'],
      );
      for (var folder in uncategorized) {
        final folderId = folder['id'] as int;
        await db.update(
          'bookmarks',
          {'folder_id': null},
          where: 'folder_id = ?',
          whereArgs: [folderId],
        );
        await db.delete('folders', where: 'id = ?', whereArgs: [folderId]);
      }
    }
  }

  // --- Folder Operations ---

  Future<Folder> createFolder(Folder folder) async {
    final db = await instance.database;
    final id = await db.insert('folders', folder.toMap());
    return folder.copyWith(id: id);
  }

  Future<Folder?> readFolder(int id) async {
    final db = await instance.database;
    final maps = await db.query(
      'folders',
      columns: ['id', 'name', 'created_at', 'last_modified'],
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return Folder.fromMap(maps.first);
    } else {
      return null;
    }
  }

  Future<List<Folder>> readAllFolders() async {
    final db = await instance.database;
    final result = await db.query('folders', orderBy: 'name ASC');
    return result.map((json) => Folder.fromMap(json)).toList();
  }

  Future<int> updateFolder(Folder folder) async {
    final db = await instance.database;
    return db.update(
      'folders',
      folder.toMap(),
      where: 'id = ?',
      whereArgs: [folder.id],
    );
  }

  Future<int> deleteFolder(int id) async {
    final db = await instance.database;

    // Recursively delete child folders first
    final children = await db.query(
      'folders',
      where: 'parent_id = ?',
      whereArgs: [id],
    );
    for (var child in children) {
      await deleteFolder(child['id'] as int);
    }

    // Move bookmarks in this folder to Uncategorized (null)
    await db.update(
      'bookmarks',
      {'folder_id': null},
      where: 'folder_id = ?',
      whereArgs: [id],
    );

    return await db.delete('folders', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Folder>> getChildFolders(int parentId) async {
    final db = await instance.database;
    final result = await db.query(
      'folders',
      where: 'parent_id = ?',
      whereArgs: [parentId],
      orderBy: 'name ASC',
    );
    return result.map((json) => Folder.fromMap(json)).toList();
  }

  // --- Bookmark Operations ---

  Future<List<Bookmark>> findBookmarksByUrl(String url) async {
    final db = await instance.database;
    final result = await db.query(
      'bookmarks',
      where: 'url = ?',
      whereArgs: [url],
    );
    return result.map((json) => Bookmark.fromMap(json)).toList();
  }

  Future<Bookmark> createBookmark(Bookmark bookmark) async {
    final db = await instance.database;
    final id = await db.insert('bookmarks', bookmark.toMap());
    return bookmark.copyWith(id: id);
  }

  Future<Bookmark?> readBookmark(int id) async {
    final db = await instance.database;
    final maps = await db.query(
      'bookmarks',
      columns: [
        'id',
        'url',
        'title',
        'description',
        'image_url',
        'folder_id',
        'created_at',
        'last_modified',
        'tags',
      ],
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return Bookmark.fromMap(maps.first);
    } else {
      return null;
    }
  }

  Future<List<Bookmark>> readAllBookmarks({
    String orderBy = 'last_modified DESC',
  }) async {
    final db = await instance.database;
    final result = await db.query('bookmarks', orderBy: orderBy);
    return result.map((json) => Bookmark.fromMap(json)).toList();
  }

  Future<List<Bookmark>> readBookmarksInFolder(
    int folderId, {
    String orderBy = 'last_modified DESC',
  }) async {
    final db = await instance.database;
    final result = await db.query(
      'bookmarks',
      where: 'folder_id = ?',
      whereArgs: [folderId],
      orderBy: orderBy,
    );
    return result.map((json) => Bookmark.fromMap(json)).toList();
  }

  Future<int> updateBookmark(Bookmark bookmark) async {
    final db = await instance.database;
    return db.update(
      'bookmarks',
      bookmark.toMap(),
      where: 'id = ?',
      whereArgs: [bookmark.id],
    );
  }

  Future<int> deleteBookmark(int id) async {
    final db = await instance.database;
    return await db.delete('bookmarks', where: 'id = ?', whereArgs: [id]);
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}
