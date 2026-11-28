unit uPreviewFit;

interface

uses
  Winapi.Windows, System.SysUtils, System.Math, System.Classes,
  System.Generics.Collections,
  Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.ComCtrls,
  uTitleBar;

type
  // Wspolny timer suwakow podgladu: OnChange suwaka nie przelicza podgladu
  // od razu, tylko najwyzej co 30 ms (ok. 30 klatek/s); po puszczeniu suwaka
  // ostatnia pozycja zawsze zostaje pokazana. Bez tego przy szybkim ruchu
  // podglad trzepotal (przeliczenie przy kazdym kroku, rysowanie nierowno).
  // Podpinany automatycznie przez FitPreviewToDialog - okna nie wymagaja zmian.
  TPreviewThrottle = class(TComponent)
  private
    FTimer: TTimer;
    FPB: TPaintBox;
    FHandlers: TDictionary<TTrackBar, TNotifyEvent>;
    FPending: TList<TTrackBar>;
    procedure TrackChange(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure HookIn(Root: TWinControl);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Hook(Root: TWinControl; PB: TPaintBox);
  end;

procedure FitPreviewToDialog(Dlg: TForm; PB: TPaintBox; ImgW, ImgH: Integer); overload;
procedure FitPreviewToDialog(Dlg: TForm; Host: TWinControl; PB: TPaintBox; ImgW, ImgH: Integer); overload;
// Podpina wspolny timer suwakow w oknie (idempotentne). PB moze byc nil -
// wtedy po przeliczeniu odswiezane jest cale okno. Wolane tez z TFotoForm.DoShow.
procedure HookPreviewThrottle(Dlg: TForm; PB: TPaintBox);

implementation

{ TPreviewThrottle }

constructor TPreviewThrottle.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHandlers := TDictionary<TTrackBar, TNotifyEvent>.Create;
  FPending := TList<TTrackBar>.Create;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 30;
  FTimer.OnTimer := Tick;
end;

destructor TPreviewThrottle.Destroy;
begin
  FTimer.Enabled := False;
  FreeAndNil(FPending);
  FreeAndNil(FHandlers);
  inherited;
end;

procedure TPreviewThrottle.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation = opRemove then
  begin
    if AComponent = FPB then
      FPB := nil;
    if (AComponent is TTrackBar) and Assigned(FHandlers) then
    begin
      FHandlers.Remove(TTrackBar(AComponent));
      FPending.Remove(TTrackBar(AComponent));
    end;
  end;
end;

procedure TPreviewThrottle.Hook(Root: TWinControl; PB: TPaintBox);
begin
  if Assigned(PB) and (FPB <> PB) then
  begin
    FPB := PB;
    if Assigned(PB) then
      PB.FreeNotification(Self);
  end;
  HookIn(Root);
end;

procedure TPreviewThrottle.HookIn(Root: TWinControl);
var
  I: Integer;
  C: TControl;
  TB: TTrackBar;
  M: TNotifyEvent;
begin
  M := TrackChange;
  for I := 0 to Root.ControlCount - 1 do
  begin
    C := Root.Controls[I];
    if C is TTrackBar then
    begin
      TB := TTrackBar(C);
      // tylko suwaki z wlasna obsluga, i nie podpiete drugi raz
      if Assigned(TB.OnChange) and
         (TMethod(TB.OnChange).Data <> TMethod(M).Data) then
      begin
        FHandlers.AddOrSetValue(TB, TB.OnChange);
        TB.FreeNotification(Self);
        TB.OnChange := TrackChange;
      end;
    end
    else if C is TWinControl then
      HookIn(TWinControl(C));
  end;
end;

procedure TPreviewThrottle.TrackChange(Sender: TObject);
begin
  if (Sender is TTrackBar) and not FPending.Contains(TTrackBar(Sender)) then
    FPending.Add(TTrackBar(Sender));
  FTimer.Enabled := True;
end;

procedure TPreviewThrottle.Tick(Sender: TObject);
var
  List: TArray<TTrackBar>;
  TB: TTrackBar;
  H: TNotifyEvent;
begin
  FTimer.Enabled := False;
  List := FPending.ToArray;
  FPending.Clear;
  for TB in List do
    if FHandlers.TryGetValue(TB, H) and Assigned(H) then
      H(TB);
  // rysuj od razu, nie czekaj az Windows znajdzie czas
  if Assigned(FPB) then
    FPB.Update;
  // pozostale podglady okna (np. powiekszenie 100%, okna bez FitPreviewToDialog)
  if (Owner is TWinControl) and TWinControl(Owner).HandleAllocated then
    RedrawWindow(TWinControl(Owner).Handle, nil, 0, RDW_UPDATENOW or RDW_ALLCHILDREN);
end;

procedure HookPreviewThrottle(Dlg: TForm; PB: TPaintBox);
var
  I: Integer;
  T: TPreviewThrottle;
begin
  T := nil;
  for I := 0 to Dlg.ComponentCount - 1 do
    if Dlg.Components[I] is TPreviewThrottle then
    begin
      T := TPreviewThrottle(Dlg.Components[I]);
      Break;
    end;
  if T = nil then
    T := TPreviewThrottle.Create(Dlg);
  T.Hook(Dlg, PB);
end;

procedure FitPreviewToDialog(Dlg: TForm; PB: TPaintBox; ImgW, ImgH: Integer);
var
  ParentCtrl: TWinControl;
begin
  if Dlg is TFotoForm then
  begin
    ParentCtrl := TFotoForm(Dlg).ContentParent;
    if ParentCtrl.ControlCount = 0 then
      ParentCtrl := Dlg;
  end else
    ParentCtrl := Dlg;
  FitPreviewToDialog(Dlg, ParentCtrl, PB, ImgW, ImgH);
end;

procedure FitPreviewToDialog(Dlg: TForm; Host: TWinControl; PB: TPaintBox; ImgW, ImgH: Integer);
var
  Scale: Double;
  PW, PH, Delta, I, MaxBottom, Gap: Integer;
  C: TControl;
begin
  if (ImgW <= 0) or (ImgH <= 0) then Exit;
  if Host = nil then Exit;

  Dlg.DoubleBuffered := True;
  // Podglad nieprzezroczysty: Invalidate bez wymazywania tla - inaczej panel
  // tresci (ParentBackground) rysuje tlo formy prosto na ekranie przed
  // buforowanym malowaniem i podglad miga przy ruchu suwakiem
  // (TWinControl.WMEraseBkgnd). Kazdy pboxPreviewPaint zaczyna od
  // FillRect(ClientRect), wiec zamalowuje caly obszar; jak w fMain.pas:2751.
  PB.ControlStyle := PB.ControlStyle + [csOpaque];
  HookPreviewThrottle(Dlg, PB);

  if Dlg is TFotoForm then
    Gap := TFotoForm(Dlg).TitleBarGap
  else
    Gap := 0;

  Scale := Min(400.0 / ImgW, 400.0 / ImgH);
  if Scale > 1.0 then Scale := 1.0;
  PW := Max(1, Round(ImgW * Scale));
  PH := Max(1, Round(ImgH * Scale));

  Delta := PH - PB.Height;
  PB.Width := PW;
  PB.Height := PH;

  if PW < Host.Width - 30 then
    PB.Left := (Host.Width - PW) div 2
  else
    PB.Left := 15;

  MaxBottom := PB.Top + PH;

  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if C = PB then Continue;
    if C.Top > PB.Top + (PB.Height - Delta) then
      C.Top := C.Top + Delta;
    if C.Top + C.Height > MaxBottom then
      MaxBottom := C.Top + C.Height;
  end;

  Dlg.ClientHeight := MaxBottom + 10 + Gap;
end;

end.
