import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/media/data/media_library_browse_api.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/storage_connections_api.dart';

void main() {
  test('MediaLibraryDto parses dual-mode managed and external_scan fields', () {
    final dto = MediaLibraryDto.fromJson(<String, dynamic>{
      'id': 12,
      'name': '外部JAV库',
      'connection_id': 3,
      'connection_name': '115主账号',
      'provider_key': 'cloud115',
      'library_mode': 'external_scan',
      'content_kind': 'jav',
      'library_config': <String, dynamic>{
        'scan_roots': <Map<String, dynamic>>[
          <String, dynamic>{
            'root_key': 'r1',
            'root_ref': <String, dynamic>{'cid': '100'},
            'display_path': '/jav',
          },
        ],
      },
      'scan_settings': <String, dynamic>{
        'auto_scan_enabled': true,
        'prefer_local_nfo': true,
        'fallback_online_scrape': false,
      },
      'is_scanning': true,
      'item_count': 42,
      'unmatched_count': 3,
      'preview_covers': <Map<String, dynamic>>[
        <String, dynamic>{'origin': '/covers/1.jpg'},
      ],
    });

    expect(dto.isExternalScan, isTrue);
    expect(dto.isJavScan, isTrue);
    expect(dto.isManaged, isFalse);
    expect(dto.connectionId, 3);
    expect(dto.connectionName, '115主账号');
    expect(dto.itemCount, 42);
    expect(dto.unmatchedCount, 3);
    expect(dto.previewCovers, <String>['/covers/1.jpg']);
  });

  test('StorageConnectionDto parses account, space usage, and flags', () {
    final conn = StorageConnectionDto.fromJson(<String, dynamic>{
      'id': 7,
      'name': '115主账号',
      'provider_key': 'cloud115',
      'provider_display_name': '115 网盘',
      'account_key': 'uid-99',
      'library_count': 3,
      'supports_external_scan': true,
      'supports_external_scan_sidecars': false,
      'supports_connection_browse': true,
      'space_usage': <String, dynamic>{
        'total_bytes': 1000,
        'used_bytes': 200,
        'free_bytes': 800,
      },
    });
    expect(conn.id, 7);
    expect(conn.accountKey, 'uid-99');
    expect(conn.libraryCount, 3);
    expect(conn.supportsExternalScan, isTrue);
    expect(conn.supportsExternalScanSidecars, isFalse);
    expect(conn.spaceUsage?.freeBytes, 800);

    final localConn = StorageConnectionDto.fromJson(<String, dynamic>{
      'id': 8,
      'name': '本地磁盘',
      'provider_key': 'local',
      'supports_external_scan': true,
      'supports_external_scan_sidecars': true,
    });
    expect(localConn.supportsExternalScanSidecars, isTrue);

    final legacyConn = StorageConnectionDto.fromJson(<String, dynamic>{
      'id': 9,
      'name': '旧连接',
      'provider_key': 'cloud115',
    });
    expect(legacyConn.supportsExternalScanSidecars, isFalse);
  });

  test('StorageProviderCatalogDto parses external scan and sidecar flags', () {
    final localProvider = StorageProviderCatalogDto.fromJson(<String, dynamic>{
      'provider_key': 'local',
      'display_name': '本地存储',
      'supports_external_scan': true,
      'supports_external_scan_sidecars': true,
      'supports_connection_browse': true,
    });
    expect(localProvider.supportsExternalScan, isTrue);
    expect(localProvider.supportsExternalScanSidecars, isTrue);

    final cloudProvider = StorageProviderCatalogDto.fromJson(<String, dynamic>{
      'provider_key': 'cloud115',
      'display_name': '115 网盘',
      'supports_external_scan': true,
    });
    expect(cloudProvider.supportsExternalScan, isTrue);
    expect(cloudProvider.supportsExternalScanSidecars, isFalse);
  });

  test('LibraryFolderBrowseDto detects leaf-season folders correctly', () {
    final seasonView = LibraryFolderBrowseDto.fromJson(<String, dynamic>{
      'library_id': 5,
      'library_name': '主播合集',
      'library_mode': 'external_scan',
      'content_kind': 'video',
      'current_path': '主播A',
      'total_descendant_items': 20,
      'direct_item_count': 2,
      'breadcrumbs': <Map<String, dynamic>>[
        <String, dynamic>{'name': '主播合集', 'path': ''},
        <String, dynamic>{'name': '主播A', 'path': '主播A'},
      ],
      'subfolders': <Map<String, dynamic>>[
        <String, dynamic>{
          'name': '2024',
          'path': '主播A/2024',
          'item_count': 10,
          'child_folder_count': 0,
        },
        <String, dynamic>{
          'name': '2025',
          'path': '主播A/2025',
          'item_count': 8,
          'child_folder_count': 0,
        },
      ],
      'items': <String, dynamic>{
        'page': 1,
        'page_size': 40,
        'total': 0,
        'items': <dynamic>[],
      },
    });
    expect(seasonView.isLeafSeasonLevel, isTrue);

    final deepTree = LibraryFolderBrowseDto.fromJson(<String, dynamic>{
      'library_id': 5,
      'library_name': '主播合集',
      'library_mode': 'external_scan',
      'content_kind': 'video',
      'current_path': '大类',
      'subfolders': <Map<String, dynamic>>[
        <String, dynamic>{
          'name': '主播A',
          'path': '大类/主播A',
          'item_count': 18,
          'child_folder_count': 2,
        },
      ],
      'items': <String, dynamic>{
        'page': 1,
        'page_size': 40,
        'total': 0,
        'items': <dynamic>[],
      },
    });
    expect(deepTree.isLeafSeasonLevel, isFalse);
  });

  test('UnmatchedMediaDto parses error metadata and preview url', () {
    final item = UnmatchedMediaDto.fromJson(<String, dynamic>{
      'media_id': 99,
      'library_id': 5,
      'file_name': 'MIDE-777.mp4',
      'relative_path': 'misc/MIDE-777.mp4',
      'folder_path': 'misc',
      'file_size_bytes': 1024,
      'match_status': 'unmatched',
      'match_error_reason': 'scrape_disabled',
      'parsed_movie_number': 'MIDE-777',
      'preview_image': <String, dynamic>{
        'origin': '/unmatched/99/preview.webp',
      },
      'play_url': '/files/media/99',
    });
    expect(item.mediaId, 99);
    expect(item.parsedMovieNumber, 'MIDE-777');
    expect(item.previewImageUrl, '/unmatched/99/preview.webp');
    expect(item.playUrl, '/files/media/99');
  });
}
