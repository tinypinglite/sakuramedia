/// 媒体缩略图后台生成状态，与后端 `MediaThumbnailGenerationState` 对应。
enum MediaThumbnailGenerationState {
  pending,
  retryWait,
  terminal,
  succeeded,
  unknown,
}

extension MediaThumbnailGenerationStateX on MediaThumbnailGenerationState {
  static MediaThumbnailGenerationState fromWire(dynamic value) =>
      switch (value) {
        'pending' => MediaThumbnailGenerationState.pending,
        'retry_wait' => MediaThumbnailGenerationState.retryWait,
        'terminal' => MediaThumbnailGenerationState.terminal,
        'succeeded' => MediaThumbnailGenerationState.succeeded,
        _ => MediaThumbnailGenerationState.unknown,
      };
}
