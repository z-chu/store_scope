/// Raw data paired with the UI model derived from it.
///
/// Keeps the original ([R]) next to what the UI renders ([U]), so actions
/// such as "open details" can still reach the raw item.
class UiData<R, U> {
  /// The original data.
  final R raw;

  /// The model the UI renders.
  final U uiModel;

  const UiData({required this.raw, required this.uiModel});

  UiData<R, U> copyWith({R? raw, U? uiModel}) {
    return UiData(raw: raw ?? this.raw, uiModel: uiModel ?? this.uiModel);
  }

  /// Creates a [UiData] by deriving the UI model from [raw].
  static UiData<R, U> from<R, U>({
    required R raw,
    required U Function(R raw) transform,
  }) {
    return UiData(raw: raw, uiModel: transform(raw));
  }

  /// Transforms the UI model, keeping [raw] unchanged.
  UiData<R, NewU> transformUiModel<NewU>(NewU Function(U uiModel) transform) {
    return UiData(raw: raw, uiModel: transform(uiModel));
  }

  /// Combines [raw] and [uiModel] into a single value.
  T map<T>({required T Function(R raw, U uiModel) transform}) {
    return transform(raw, uiModel);
  }
}

extension UiDataListExt<R, U> on List<UiData<R, U>> {
  /// The raw data of every item.
  List<R> get raws => map((e) => e.raw).toList();

  /// The UI model of every item.
  List<U> get uiModels => map((e) => e.uiModel).toList();
}
