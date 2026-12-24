unit uWrappedCheck;

// Pola wyboru z zawijanym napisem (WordWrap): kwadracik przy pierwszym wierszu.
// VCL pod motywem rysuje go w polowie wysokosci kontrolki, wiec przy dwoch
// wierszach wisi miedzy nimi (TCheckBoxStyleHook.Paint). Klasa rejestruje sie
// sama dla calego programu; pola bez WordWrap rysuje VCL jak dotad.

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Themes;

type
  TWrappedCheckStyleHook = class(TCheckBoxStyleHook)
  strict protected
    procedure Paint(Canvas: TCanvas); override;
  end;

// To samo bez motywu (wyglad "Windows"): styl BS_TOP kontrolki systemowej.
procedure AlignWrappedChecks(AForm: TCustomForm);

implementation

procedure TWrappedCheckStyleHook.Paint(Canvas: TCanvas);
const
  cTextFlags = DT_LEFT or DT_EXPANDTABS or DT_WORDBREAK;
  cTopPad = 2;    // jak przy jednym wierszu: wysokosc pola to tekst + 4 px
  cSpacing = 3;   // odstep kwadracika od napisu, jak w VCL
var
  Chk: TCheckBox;
  LStyle: TCustomStyleServices;
  Details: TThemedElementDetails;
  Box: TSize;
  BoxRect, TextRect: TRect;
  Txt: string;
  LineH, TextH, Y: Integer;
begin
  LStyle := StyleServices;
  if not (Control is TCheckBox) or not TCheckBox(Control).WordWrap or
    (Control.BiDiMode <> bdLeftToRight) or
    (TCheckBox(Control).Alignment <> taRightJustify) or not LStyle.Available then
  begin
    inherited;
    Exit;
  end;
  Chk := TCheckBox(Control);
  Txt := Chk.Caption;
  Details := LStyle.GetElementDetails(
    GetDrawState(TCheckBoxState(SendMessage(Handle, BM_GETCHECK, 0, 0))));
  if not LStyle.GetElementSize(Canvas.Handle,
    LStyle.GetElementDetails(tbCheckBoxCheckedNormal), Rect(0, 0, 20, 20),
    esActual, Box, Chk.CurrentPPI) then
  begin
    Box.cx := 13;
    Box.cy := 13;
  end;

  Canvas.Font := Chk.Font;
  LineH := Canvas.TextHeight('Wg');
  // lamanie w tej samej szerokosci co w VCL
  TextRect := Rect(0, 0, Chk.Width - Box.cx - 10, 0);
  DrawText(Canvas.Handle, PChar(Txt), Length(Txt), TextRect, cTextFlags or DT_CALCRECT);
  TextH := TextRect.Bottom;
  Y := EnsureRange((Chk.Height - TextH) div 2, 0, cTopPad);
  TextRect := Bounds(Box.cx + cSpacing, Y, TextRect.Right, TextH);
  BoxRect := Bounds(0, Max(0, Y + (LineH - Box.cy) div 2), Box.cx, Box.cy);

  LStyle.DrawElement(Canvas.Handle, Details, BoxRect, nil, Chk.CurrentPPI);
  DrawControlText(Canvas, Details, Txt, TextRect, cTextFlags);

  if Chk.Focused and (Txt <> '') then
  begin
    InflateRect(TextRect, 2, 1);
    TextRect.Top := Max(0, TextRect.Top);
    TextRect.Bottom := Min(Chk.Height, TextRect.Bottom);
    Canvas.Brush.Color := LStyle.GetSystemColor(clBtnFace);
    Canvas.DrawFocusRect(TextRect);
  end;
end;

procedure AlignWrappedChecks(AForm: TCustomForm);
var
  I: Integer;
  Chk: TCheckBox;
begin
  for I := 0 to AForm.ComponentCount - 1 do
    if AForm.Components[I] is TCheckBox then
    begin
      Chk := TCheckBox(AForm.Components[I]);
      if not Chk.WordWrap then Continue;
      SetWindowLong(Chk.Handle, GWL_STYLE,
        GetWindowLong(Chk.Handle, GWL_STYLE) or BS_TOP);
      Chk.Invalidate;
    end;
end;

initialization
  TCustomStyleEngine.RegisterStyleHook(TCheckBox, TWrappedCheckStyleHook);

finalization
  TCustomStyleEngine.UnRegisterStyleHook(TCheckBox, TWrappedCheckStyleHook);

end.
