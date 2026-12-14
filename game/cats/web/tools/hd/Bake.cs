using UnityEditor;
using UnityEngine;
using System.IO;
using System.Linq;
using System.Collections.Generic;
public class Bake {
 [System.Serializable] class Row {
 public string name,tex,file;
 public Color color;
 public int count,indices;
 }
 public static void Run(){
 using(var log=new StreamWriter("../models.log"))
 using(var w=new BinaryWriter(File.Create("../models.bin"))){
 foreach(string path in AssetDatabase.GetAllAssetPaths().Where(p=>p.StartsWith("Assets/")&&p.EndsWith(".prefab"))){
 var go=AssetDatabase.LoadAssetAtPath<GameObject>(path);
 if(!go||go.name.Contains("TT_demo"))continue;
 var skip=new HashSet<Renderer>();
 foreach(var lod in go.GetComponentsInChildren<LODGroup>())
 foreach(var l in lod.GetLODs().Skip(1))foreach(var rd in l.renderers)skip.Add(rd);
 foreach(var r in go.GetComponentsInChildren<MeshRenderer>()){
 if(skip.Contains(r)||!r.enabled)continue;
 var f=r.GetComponent<MeshFilter>(); if(!f||!f.sharedMesh)continue;
 Mesh m=f.sharedMesh;var pos=m.vertices;var uv=m.uv;var nor=m.normals;
 var tr=go.transform.worldToLocalMatrix*r.localToWorldMatrix;
 for(int i=0;i<m.subMeshCount && i<r.sharedMaterials.Length;i++){
 Material mat=r.sharedMaterials[i];if(!mat)continue;
 var color=mat.HasProperty("_BaseColor")?mat.GetColor("_BaseColor"):mat.HasProperty("_Color")?mat.color:Color.white;
 var tex=mat.HasProperty("_BaseMap")?mat.GetTexture("_BaseMap"):null;
 if(!tex && mat.HasProperty("_MainTex"))tex=mat.GetTexture("_MainTex");
 var idx=m.GetTriangles(i);

 // URP shader absent in a clean Built-in editor. Read saved material slots too.
 var so=new SerializedObject(mat);
 var saved=so.FindProperty("m_SavedProperties.m_TexEnvs");
 for(int k=0;k<saved.arraySize&&!tex;k++){
   var pair=saved.GetArrayElementAtIndex(k);
   string key=pair.FindPropertyRelative("first").stringValue;
   if(key=="_BaseMap"||key=="_MainTex")tex=pair.FindPropertyRelative("second.m_Texture").objectReferenceValue as Texture;
 }
 var colors=so.FindProperty("m_SavedProperties.m_Colors");
 for(int k=0;k<colors.arraySize;k++){
   var pair=colors.GetArrayElementAtIndex(k);
   string key=pair.FindPropertyRelative("first").stringValue;
   if(key=="_BaseColor"||key=="_Color")color=pair.FindPropertyRelative("second").colorValue;
   if(key=="_BaseColor")break;
 }
 var row=new Row{name=go.name,tex=tex?AssetDatabase.GetAssetPath(tex):"",file=AssetDatabase.GetAssetPath(m),color=color,count=pos.Length,indices=idx.Length};
 log.WriteLine(JsonUtility.ToJson(row));
 var nt=tr.inverse.transpose;
 for(int j=0;j<pos.Length;j++){
 var v=tr.MultiplyPoint3x4(pos[j]);var n=nt.MultiplyVector(nor[j]).normalized;
 var u=j<uv.Length?uv[j]:Vector2.zero;
 w.Write(-v.x); w.Write(v.y); w.Write(v.z); w.Write(-n.x); w.Write(n.y); w.Write(n.z); w.Write(u.x); w.Write(u.y);
 // A shared source vertex can belong to different materials. Each slot owns its vertex stream.
 w.Write(color.r); w.Write(color.g); w.Write(color.b);
 }
 if(tr.determinant>0)System.Array.Reverse(idx);
 foreach(int t in idx)w.Write(t);
 }
 }
 }
 }
 }
}
