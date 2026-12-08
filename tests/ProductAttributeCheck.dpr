program ProductAttributeCheck;
{$APPTYPE CONSOLE}
uses
  System.SysUtils, System.JSON, Data.DB,
  FireDAC.Comp.Client, FireDAC.Stan.Intf,
  duimp.dom.DataModules.damProducts;
type
  TProductsAccess = class(TdamProducts)
  public
    function Serialize(Data: TDataSet): TJSONObject;
  end;
function TProductsAccess.Serialize(Data: TDataSet): TJSONObject;
begin
  Result := DataSetToJSONObject(Data);
end;
var
  Products: TProductsAccess;
  Data: TFDMemTable;
  ValueField: TField;
procedure Check(Condition: Boolean; const Message: string);
begin
  if not Condition then raise Exception.Create(Message);
end;
procedure SetValue(const Value: string);
begin
  Data.Edit;
  ValueField.AsString := Value;
  Data.Post;
end;
procedure CheckValue(const Stored, Expected: string);
var
  Payload, Parsed: TJSONObject;
begin
  SetValue(Stored);
  Payload := Products.Serialize(Data);
  try
    Parsed := TJSONObject.ParseJSONValue(Payload.ToJSON) as TJSONObject;
    try
      Check(Parsed.GetValue('valor') is TJSONString, 'Attribute value must be a JSON string');
      Check(Parsed.GetValue<string>('valor') = Expected, 'Incorrect value for ' + Stored);
      Check(Parsed.GetValue('descricao') is TJSONString, 'Description was converted into a boolean');
      Check(Parsed.GetValue<string>('descricao') = 'SIM', 'Description changed');
      Check(Parsed.GetValue('conhecido') is TJSONBool, 'Real boolean field must remain boolean');
      Check(Parsed.GetValue<Boolean>('conhecido'), 'Real boolean field changed');
    finally Parsed.Free; end;
  finally Payload.Free; end;
end;
var
  Payload: TJSONObject;
  Rejected: Boolean;
begin
  Products := nil;
  Data := nil;
  try
    try
      // CreateNew avoids loading the application DFM or opening any database.
      Products := TProductsAccess.CreateNew(nil);
      Data := TFDMemTable.Create(nil);
      Data.FieldDefs.Add('atributo', ftString, 25);
      Data.FieldDefs.Add('valor', ftString, 100);
      Data.FieldDefs.Add('formaPreenchimento', ftString, 25);
      Data.FieldDefs.Add('descricao', ftString, 100);
      Data.FieldDefs.Add('conhecido', ftBoolean);
      Data.CreateDataSet;
      Data.FieldByName('formaPreenchimento').Tag := 1;
      Data.AppendRecord(['ATT_15900', 'False', 'BOOLEANO', 'SIM', True]);
      ValueField := Data.FieldByName('valor');
      Products.qryATTAtributo := Data.FieldByName('atributo') as TStringField;
      Products.qryATTformaPreenchimento := Data.FieldByName('formaPreenchimento') as TStringField;
      ValueField.OnGetText := Products.qryATTvalorGetText;
      ValueField.OnSetText := Products.qryATTvalorSetText;
      Check(ValueField.DisplayText = 'N' + #$00C3 + 'O', 'Visual NO label changed');
      CheckValue('False', 'false');
      CheckValue('FALSE', 'false');
      CheckValue('false', 'false');
      CheckValue('0', 'false');
      CheckValue('N' + #$00C3 + 'O', 'false');
      CheckValue('NAO', 'false');
      CheckValue(' true ', 'true');
      CheckValue('True', 'true');
      CheckValue('TRUE', 'true');
      CheckValue('1', 'true');
      CheckValue('SIM', 'true');
      Writeln('PASS: actual exporter normalizes boolean attributes to lowercase JSON strings');
      Data.Edit;
      ValueField.Text := 'N' + #$00C3 + 'O';
      Data.Post;
      Check(ValueField.AsString = 'false', 'Editor did not store canonical false');
      Check(ValueField.DisplayText = 'N' + #$00C3 + 'O', 'Editor must still display NO');
      Data.Edit;
      ValueField.Text := 'SIM';
      Data.Post;
      Check(ValueField.AsString = 'true', 'Editor did not store canonical true');
      Check(ValueField.DisplayText = 'SIM', 'Editor must still display YES');
      Writeln('PASS: editor displays SIM/NAO and stores true/false');
      CheckValue('', '');
      Data.Edit; ValueField.Clear; Data.Post;
      Payload := Products.Serialize(Data);
      try Check(Payload.GetValue('valor') is TJSONNull, 'Null must not become false'); finally Payload.Free; end;
      Rejected := False;
      SetValue('TALVEZ');
      try
        Payload := Products.Serialize(Data);
        Payload.Free;
      except
        on E: EConvertError do Rejected := Pos('ATT_15900', E.Message) > 0;
      end;
      Check(Rejected, 'Invalid boolean must identify the attribute');
      Writeln('PASS: empty/null attributes are preserved and invalid values are rejected');
      Data.Edit;
      Data.FieldByName('formaPreenchimento').AsString := 'TEXTO';
      Data.Post;
      CheckValue('SIM', 'SIM');
      CheckValue('False', 'False');
      Writeln('PASS: text attributes and native boolean fields retain their original types and values');
    except
      on E: Exception do begin Writeln('FAIL: ', E.Message); ExitCode := 1; end;
    end;
  finally
    Data.Free;
    Products.Free;
  end;
end.
