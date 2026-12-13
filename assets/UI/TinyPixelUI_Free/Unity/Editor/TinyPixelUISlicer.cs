// Tiny Pixel UI - Unity importer.
// Put the TinyPixelUI folder anywhere under Assets. Every PNG in it is imported as a pixel-perfect sprite
// (Point filter, no compression) and the panels, buttons, bars and frames get their nine-slice borders
// from slices.json, so Image Type "Sliced" works straight away.
// Menu: Tools > Tiny Pixel UI > Reimport all  (use it once if the files were added before this script).
#if UNITY_EDITOR
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;
using UnityEditor;
using UnityEngine;

public class TinyPixelUISlicer : AssetPostprocessor
{
    static Dictionary<string, Vector4> cache;

    static Dictionary<string, Vector4> Slices()
    {
        if (cache != null) return cache;
        cache = new Dictionary<string, Vector4>();
        foreach (var guid in AssetDatabase.FindAssets("slices"))
        {
            var p = AssetDatabase.GUIDToAssetPath(guid);
            if (!p.Contains("TinyPixelUI") || !p.EndsWith("slices.json")) continue;
            var txt = File.ReadAllText(p);
            var rx = new Regex("\"([a-z0-9_]+/[a-z0-9_]+)\"\\s*:\\s*\\{\\s*\"left\"\\s*:\\s*(\\d+)\\s*,\\s*\"top\"\\s*:\\s*(\\d+)\\s*,\\s*\"right\"\\s*:\\s*(\\d+)\\s*,\\s*\"bottom\"\\s*:\\s*(\\d+)");
            foreach (Match m in rx.Matches(txt))
                // Unity order: left, bottom, right, top
                cache[m.Groups[1].Value] = new Vector4(int.Parse(m.Groups[2].Value), int.Parse(m.Groups[5].Value), int.Parse(m.Groups[4].Value), int.Parse(m.Groups[3].Value));
            break;
        }
        return cache;
    }

    void OnPreprocessTexture()
    {
        var path = assetPath.Replace('\\', '/');
        if (!path.Contains("TinyPixelUI") || !path.EndsWith(".png")) return;
        var ti = (TextureImporter)assetImporter;
        ti.textureType = TextureImporterType.Sprite;
        ti.spriteImportMode = SpriteImportMode.Single;
        ti.filterMode = FilterMode.Point;
        ti.mipmapEnabled = false;
        ti.textureCompression = TextureImporterCompression.Uncompressed;
        ti.alphaIsTransparency = true;
        int k = path.Contains("/4x/") ? 4 : 1;
        ti.spritePixelsPerUnit = 16 * k;
        var parts = path.Split('/');
        if (parts.Length < 2) return;
        var key = parts[parts.Length - 2] + "/" + Path.GetFileNameWithoutExtension(path);
        Vector4 b;
        if (Slices().TryGetValue(key, out b)) ti.spriteBorder = b * k;
    }

    [MenuItem("Tools/Tiny Pixel UI/Reimport all")]
    static void ReimportAll()
    {
        cache = null;
        AssetDatabase.StartAssetEditing();
        try
        {
            foreach (var guid in AssetDatabase.FindAssets("t:Texture2D"))
            {
                var p = AssetDatabase.GUIDToAssetPath(guid);
                if (p.Contains("TinyPixelUI")) AssetDatabase.ImportAsset(p);
            }
        }
        finally { AssetDatabase.StopAssetEditing(); }
        Debug.Log("Tiny Pixel UI: sprites reimported with nine-slice borders.");
    }
}
#endif
