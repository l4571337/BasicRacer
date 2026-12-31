"""Identity and license checks for the explicitly approved waitress VRM.

The source is user-supplied; validation is local and never downloads a model.
"""

import hashlib
import json
from pathlib import Path
import struct

WAITRESS_PAGE_URL = "https://hub.vroid.com/en/characters/3847115971111863931/models/7796218920145204443"
WAITRESS_MODEL_ID = "7796218920145204443"
WAITRESS_VERSION_ID = "4255631416650699596"
WAITRESS_SHA256 = "0feafc37e07d46b4aefdbb48241aa92352d5d36cc5ce8187f97212b0a35b5ad2"
WAITRESS_REFERENCE = "AvatarSample_B Waitress (VRoid custom license)"
WAITRESS_LICENSE_URL = (
    "https://hub.vroid.com/license?allowed_to_use_user=everyone"
    "&characterization_allowed_user=everyone&corporate_commercial_use=allow"
    "&credit=unnecessary&modification=allow&personal_commercial_use=profit"
    "&redistribution=allow&sexual_expression=allow&version=1"
    "&violent_expression=allow"
)


def validate_waitress_source(path):
    """Return source metadata only for the exact reviewed, user-supplied VRM."""
    source = Path(path)
    data = source.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    if len(data) != 20_809_556 or digest != WAITRESS_SHA256:
        raise RuntimeError(
            "Waitress source must be the exact reviewed VRM; expected SHA-256 "
            + WAITRESS_SHA256 + ", got " + digest
        )
    if data[:4] != b"glTF":
        raise RuntimeError("Waitress source is not a binary glTF/VRM file: " + str(source))
    json_length = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20:20 + json_length])
    vrm = document.get("extensions", {}).get("VRM", {})
    meta = vrm.get("meta", {})
    expected = {
        "specVersion": "0.0",
        "exporterVersion": "VRoid Studio-1.0.2",
    }
    for key, value in expected.items():
        if vrm.get(key) != value:
            raise RuntimeError("Unexpected waitress VRM " + key + " in " + str(source))
    expected_meta = {
        "licenseName": "Other",
        "allowedUserName": "Everyone",
        "commercialUssageName": "Allow",
        "otherLicenseUrl": WAITRESS_LICENSE_URL,
        "otherPermissionUrl": WAITRESS_LICENSE_URL,
    }
    for key, value in expected_meta.items():
        if meta.get(key) != value:
            raise RuntimeError("Unexpected waitress license metadata " + key)
    if document.get("asset", {}).get("generator") != "UniGLTF-1.28":
        raise RuntimeError("Unexpected waitress glTF generator")

    triangles = 0
    for mesh in document.get("meshes", []):
        for primitive in mesh.get("primitives", []):
            triangles += document["accessors"][primitive["indices"]]["count"] // 3
    if triangles != 29_937 or len(document.get("materials", [])) != 17:
        raise RuntimeError("Unexpected waitress source geometry")

    print(
        "VALIDATED_WAITRESS_SOURCE",
        "model=" + WAITRESS_MODEL_ID,
        "version=" + WAITRESS_VERSION_ID,
        "sha256=" + digest,
    )
    return {
        "reference": WAITRESS_REFERENCE,
        "reference_url": WAITRESS_PAGE_URL,
        "source_profile": "waitress",
        "source_model_id": WAITRESS_MODEL_ID,
        "source_version": WAITRESS_VERSION_ID,
        "source_sha256": digest,
        "license_url": WAITRESS_LICENSE_URL,
    }
