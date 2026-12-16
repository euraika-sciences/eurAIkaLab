(* ::Package:: *)
(* WPPlot.wl - Wild Peaches house style for Wolfram Language plots.

   Get["path/to/WPPlot.wl"];
   WPUse[];
   p = ListLinePlot[{data1, data2}, FrameLabel -> {"Time (h)", "Area (cm\.b2)"}];
   WPSave[p, "slime-area", "alt" -> "...", "data" -> {"data/area.csv"}, "seed" -> 1]

   WPSave refuses a plot that breaks the house rules and writes
   <project>/img/<name>.png (2x) and <project>/plots/<name>.json.
   Free option: the Wolfram Engine (free for personal use) runs this the same way.
*)

BeginPackage["WPPlot`"];

WPUse::usage = "WPUse[] sets the house style as default options for common plot functions.";
WPOptions::usage = "WPOptions[preset] gives the house options for a plot at a preset size.";
WPSeries::usage = "WPSeries[i] gives the PlotStyle directive for series i.";
WPColorFunction::usage = "WPColorFunction[kind] gives the house colormap (\"sequential\", \"sequential_alt\", \"diverging\").";
WPCheck::usage = "WPCheck[plot] lists house-rule violations.";
WPSave::usage = "WPSave[plot, name, opts] checks and writes img/name.png and plots/name.json.";
WPStyle::usage = "The style association generated from wp_style.yaml.";

Begin["`Private`"];

Get[FileNameJoin[{DirectoryName[$InputFileName], "WPStyleGen.wl"}]];

col[h_String] := RGBColor @@ (FromDigits[#, 16]/255. & /@ StringPartition[StringDrop[h, 1], 2]);
px := WPStyle["sizes"];
fs := WPStyle["fonts", "size"];

font[] := Module[{fams = WPStyle["fonts", "family"], have = $FontFamilies},
  SelectFirst[fams, MemberQ[have, #] &, "Times"]];

WPSeries[i_Integer] := Module[{cat = WPStyle["palette", "categorical"]},
  Directive[col[cat[[Mod[i - 1, Length[cat]] + 1]]],
    AbsoluteThickness[WPStyle["lines", "width"]]]];

WPColorFunction[kind_String: "sequential"] :=
  Blend[col /@ WPStyle["colormaps", kind], #] &;

WPOptions[preset_String: "main"] := Module[{p = WPStyle["page"], a = WPStyle["axes"], wh},
  wh = px[preset];
  {
    ImageSize -> wh,
    Background -> col[p["background"]],
    BaseStyle -> {FontFamily -> font[], FontSize -> fs["tick"], FontColor -> col[p["text"]]},
    LabelStyle -> {FontFamily -> font[], FontSize -> fs["label"], FontColor -> col[p["text"]]},
    Frame -> {{MemberQ[a["spines"], "left"], MemberQ[a["spines"], "right"]},
              {MemberQ[a["spines"], "bottom"], MemberQ[a["spines"], "top"]}},
    Axes -> False,
    FrameStyle -> Directive[col[p["text"]], AbsoluteThickness[a["spine_width"]]],
    FrameTicksStyle -> Directive[col[p["muted"]], FontSize -> fs["tick"]],
    GridLines -> If[TrueQ[a["grid"]], Automatic, None],
    GridLinesStyle -> col[p["grid"]],
    PlotStyle -> Table[WPSeries[i], {i, Length[WPStyle["palette", "categorical"]]}],
    PlotMarkers -> None,
    PlotLabel -> None,
    PlotRangePadding -> Scaled[a["margins"]]
  }];

$plotFns = {Plot, ListPlot, ListLinePlot, ParametricPlot, LogPlot, LogLogPlot,
  ListLogPlot, ListLogLogPlot, DateListPlot, Histogram, BarChart,
  DensityPlot, ContourPlot, ListDensityPlot, ListContourPlot, ArrayPlot, MatrixPlot};

WPUse[preset_String: "main"] := (
  Do[
    SetOptions[f, FilterRules[WPOptions[preset], Options[f]]];
    If[MemberQ[{DensityPlot, ContourPlot, ListDensityPlot, ListContourPlot}, f],
      SetOptions[f, ColorFunction -> WPColorFunction["sequential"]]],
    {f, $plotFns}];
  SetOptions[{BarChart, Histogram},
    ChartStyle -> (col /@ WPStyle["palette", "categorical"])];
  True);

labelText[l_] := ToString[l /. None -> "", InputForm];

WPCheck[g_] := Module[{probs = {}, fl, pl},
  fl = Quiet@Lookup[Options[g], FrameLabel, None];
  pl = Quiet@Lookup[Options[g], PlotLabel, None];
  Which[
    fl === None || fl === {} , AppendTo[probs, "no FrameLabel (x and y labels)"],
    True, Module[{flat = Flatten[{fl}]},
      If[Length[flat] < 2 || AnyTrue[flat[[;; 2]], MatchQ[#, None | ""] &],
        AppendTo[probs, "FrameLabel needs both an x and a y label"]]]];
  If[!MatchQ[pl, None | ""], AppendTo[probs, "PlotLabel: put the title in the caption"]];
  probs];

json[x_] := ExportString[x, "RawJSON"];

WPSave[g_, name_String, OptionsPattern[{"alt" -> "", "preset" -> "main",
    "data" -> {}, "seed" -> Null, "project" :> Directory[], "script" -> Null,
    "note" -> "", "strict" -> True}]] :=
 Module[{alt = OptionValue["alt"], preset = OptionValue["preset"], probs, out, meta,
   proj = OptionValue["project"], o = WPStyle["output"], side},
  If[Length[StringSplit[alt]] < 5, Return[Failure["WPSave", <|"Message" -> "alt text is required (a full sentence)"|>]]];
  probs = WPCheck[g];
  If[probs =!= {} && TrueQ[OptionValue["strict"]],
    Return[Failure["WPSave", <|"Message" -> "plot breaks house rules", "Problems" -> probs|>]]];
  out = FileNameJoin[{proj, o["out_dir"], name <> "." <> o["format"]}];
  meta = FileNameJoin[{proj, o["meta_dir"], name <> ".json"}];
  Quiet[CreateDirectory /@ DirectoryName /@ {out, meta}];
  Export[out, Show[g, ImageSize -> px[preset]],
    ImageResolution -> 72 o["scale"], Background -> col[WPStyle["page", "background"]]];
  side = <|
    "name" -> name, "image" -> FileNameJoin[{o["out_dir"], name <> "." <> o["format"]}],
    "alt" -> alt, "note" -> OptionValue["note"], "preset" -> preset,
    "size_css_px" -> px[preset], "scale" -> o["scale"],
    "script" -> Replace[OptionValue["script"], Null :> Replace[$InputFileName, "" -> Null]],
    "data" -> (<|"path" -> #, "sha256" -> FileHash[#, "SHA256", All, "HexString"]|> & /@ OptionValue["data"]),
    "seed" -> OptionValue["seed"], "style_version" -> WPStyle["version"],
    "language" -> "Wolfram Language " <> ToString[$VersionNumber],
    "font" -> font[],
    "created" -> DateString["ISODateTime"]|>;
  Export[meta, side, "RawJSON"];
  If[probs =!= {}, Print["WPSave warnings: ", probs]];
  out];

End[];
EndPackage[];
