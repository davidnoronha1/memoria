import 'dart:typed_data';

class WorkspaceRecord {
  final int? workspaceId;
  final int createdTimestamp; // Unix timestamp in milliseconds when workspace was created
  final String? name; // Optional workspace name
  
  WorkspaceRecord({
    this.workspaceId,
    required this.createdTimestamp,
    this.name,
  });

  Map<String, dynamic> toMap() {
    return {
      'workspaceId': workspaceId,
      'createdTimestamp': createdTimestamp,
      'name': name,
    };
  }

  factory WorkspaceRecord.fromMap(Map<String, dynamic> map) {
    return WorkspaceRecord(
      workspaceId: map['workspaceId'],
      createdTimestamp: map['createdTimestamp'],
      name: map['name'],
    );
  }
}

class StrokeRecord {
  final int? strokeId;
  final double x0;
  final double y0;
  final double x1;
  final double y1;
  final String type;
  final int specificId;
  final int timestampOffset; // Milliseconds offset from workspace creation time
  final Uint8List? transformationMatrix; // 4x4 transformation matrix as float32 array

  StrokeRecord({
    this.strokeId,
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
    required this.type,
    required this.specificId,
    required this.timestampOffset,
    this.transformationMatrix,
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'x0': x0,
      'y0': y0,
      'x1': x1,
      'y1': y1,
      'type': type,
      'specificId': specificId,
      'timestampOffset': timestampOffset,
      'transformation_matrix': transformationMatrix,
    };
    if (strokeId != null) {
      map['strokeId'] = strokeId!;
    }
    return map;
  }

  factory StrokeRecord.fromMap(Map<String, dynamic> map) {
    return StrokeRecord(
      strokeId: map['strokeId'],
      x0: map['x0'],
      y0: map['y0'],
      x1: map['x1'],
      y1: map['y1'],
      type: map['type'],
      specificId: map['specificId'],
      timestampOffset: map['timestampOffset'] ?? 0, // Default to 0 for backwards compatibility
      transformationMatrix: map['transformation_matrix'],
    );
  }
}

class PolylineRecord {
  final int? polylineId;
  final Uint8List points;
  final int color; // Store color as ARGB int
  final double strokeWidth;

  PolylineRecord({
    this.polylineId,
    required this.points,
    required this.color,
    required this.strokeWidth,
  });

  Map<String, dynamic> toMap() {
    return {
      'polylineId': polylineId,
      'points': points,
      'color': color,
      'strokeWidth': strokeWidth,
    };
  }

  factory PolylineRecord.fromMap(Map<String, dynamic> map) {
    return PolylineRecord(
      polylineId: map['polylineId'],
      points: map['points'],
      color: map['color'],
      strokeWidth: map['strokeWidth'],
    );
  }
}

class ImageRecord {
  final int? imageId;
  final double width;
  final double height;
  final Uint8List imageData;

  ImageRecord({
    this.imageId,
    required this.width,
    required this.height,
    required this.imageData,
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'width': width,
      'height': height,
      'imageData': imageData,
    };
    if (imageId != null) {
      map['imageId'] = imageId!;
    }
    return map;
  }

  factory ImageRecord.fromMap(Map<String, dynamic> map) {
    return ImageRecord(
      imageId: map['imageId'],
      width: map['width'],
      height: map['height'],
      imageData: map['imageData'],
    );
  }
}
