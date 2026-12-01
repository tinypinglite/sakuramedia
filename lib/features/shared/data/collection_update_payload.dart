/// 合集编辑载荷：仅下发非 `null` 字段；[name] 自动去首尾空白。
class CollectionUpdatePayload {
  const CollectionUpdatePayload({this.name, this.description});

  final String? name;
  final String? description;

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (name != null) 'name': name!.trim(),
    if (description != null) 'description': description,
  };
}
