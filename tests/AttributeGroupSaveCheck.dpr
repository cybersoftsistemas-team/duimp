program AttributeGroupSaveCheck;
{$APPTYPE CONSOLE}
uses
  System.SysUtils, Data.DB,
  FireDAC.Comp.Client, FireDAC.Stan.Intf, FireDAC.Stan.Param,
  FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.Phys.SQLite, FireDAC.Phys.SQLiteDef, FireDAC.Phys.SQLiteWrapper.Stat,
  duimp.dom.DataModules.damProducts;
type
  TProductsAccess = class(TdamProducts)
  protected
    function CreateAttributeSaveQuery: TFDQuery; override;
  end;
function TProductsAccess.CreateAttributeSaveQuery: TFDQuery;
begin
  // Use the same save orchestration and parameters with an isolated SQLite store.
  Result := TFDQuery.Create(nil);
  Result.Connection := qryATT.Connection;
  Result.SQL.Text :=
    'INSERT INTO ProdutosAtributos (Codigo_Mercadoria, NCM, Atributo, Valor) ' +
    'SELECT DISTINCT PRO.Codigo, PRO.NCM, :Atributo, :Valor FROM Produtos PRO ' +
    'JOIN NCMAtributos NAT ON NAT.NCM = PRO.NCM AND NAT.Atributo = :Atributo ' +
    'JOIN AtributosNCM ANC ON ANC.Codigo = NAT.Atributo ' +
    'WHERE PRO.NCM = :NCM ' +
    'AND instr(:ProductIds, ''<id>'' || PRO.Codigo || ''</id>'') > 0 ' +
    'AND ANC.Modalidade_Operacao = CASE PRO.Origem WHEN ''I'' THEN ''IMPORTACAO'' WHEN ''N'' THEN ''EXPORTACAO'' END ' +
    'ON CONFLICT (Codigo_Mercadoria, NCM, Atributo) DO UPDATE SET Valor = excluded.Valor';
end;
var
  Connection: TFDConnection;
  Products: TProductsAccess;
  UpdateSql: TFDUpdateSQL;
procedure Check(Condition: Boolean; const Message: string);
begin
  if not Condition then raise Exception.Create(Message);
end;
function ReadValue(Product: Integer; const AttributeCode: string): string;
begin
  Result := Connection.ExecSQLScalar(
    'SELECT coalesce(Valor, ''<NULL>'') FROM ProdutosAtributos WHERE Codigo_Mercadoria = ? AND Atributo = ?',
    [Product, AttributeCode]);
end;
procedure ChangeAttribute(const Code, Value: string; ClearValue: Boolean = False);
begin
  Check(Products.qryATT.Locate('atributo', Code, []), 'Attribute not found: ' + Code);
  Products.qryATT.Edit;
  if ClearValue then Products.qryATTvalor.Clear else Products.qryATTvalor.AsString := Value;
  Products.qryATT.Post;
end;
begin
  Connection := nil; Products := nil;
  try
    try
      Connection := TFDConnection.Create(nil);
      Connection.Params.Values['DriverID'] := 'SQLite';
      Connection.Params.Values['Database'] := ':memory:';
      Connection.LoginPrompt := False;
      Connection.Connected := True;
      Connection.ExecSQL('CREATE TABLE Produtos (Codigo int PRIMARY KEY, NCM varchar(8), Origem char(1))');
      Connection.ExecSQL('CREATE TABLE AtributosNCM (Codigo varchar(25) PRIMARY KEY, Modalidade_Operacao varchar(20), Forma varchar(20))');
      Connection.ExecSQL('CREATE TABLE NCMAtributos (NCM varchar(8), Atributo varchar(25))');
      Connection.ExecSQL('CREATE TABLE ProdutosAtributos (Codigo_Mercadoria int, NCM varchar(8), Atributo varchar(25), Valor varchar(100), PRIMARY KEY (Codigo_Mercadoria, NCM, Atributo))');
      Connection.ExecSQL('INSERT INTO Produtos VALUES (10,''65061090'',''I''),(11,''65061090'',''I''),(12,''65061090'',''I''),(13,''99999999'',''I''),(14,''65061090'',''I''),(15,''65061090'',''N'')');
      Connection.ExecSQL('INSERT INTO AtributosNCM VALUES (''ATT_15900'',''IMPORTACAO'',''BOOLEANO''),(''ATT_TEXT'',''IMPORTACAO'',''TEXTO''),(''ATT_EMPTY'',''IMPORTACAO'',''TEXTO'')');
      Connection.ExecSQL('INSERT INTO NCMAtributos SELECT ''65061090'', Codigo FROM AtributosNCM');
      Connection.ExecSQL('INSERT INTO ProdutosAtributos VALUES (10,''65061090'',''ATT_15900'',''true''),(10,''65061090'',''ATT_TEXT'',''antes''),(10,''65061090'',''ATT_EMPTY'',NULL),(11,''65061090'',''ATT_EMPTY'',''preservar''),(13,''99999999'',''ATT_TEXT'',''outra NCM''),(14,''65061090'',''ATT_TEXT'',''fora do filtro''),(15,''65061090'',''ATT_TEXT'',''outra modalidade'')');
      Products := TProductsAccess.CreateNew(nil);
      Products.qryEPR := TFDQuery.Create(Products);
      Products.qryEPR.Connection := Connection;
      Products.qryEPR.SQL.Text := 'SELECT Codigo AS prodId, NCM FROM Produtos WHERE Codigo = 10';
      Products.qryEPR.Open;
      Products.qryEPRprodId := Products.qryEPR.FieldByName('prodId') as TIntegerField;
      Products.qryEPRNCM := Products.qryEPR.FieldByName('NCM') as TStringField;
      Products.qryATT := TFDQuery.Create(Products);
      Products.qryATT.Connection := Connection;
      Products.qryATT.CachedUpdates := True;
      Products.qryATT.SQL.Text :=
        'SELECT 10 AS prodId, NAT.NCM, ANC.Codigo AS atributo, ANC.Forma AS formaPreenchimento, PAT.Valor AS valor ' +
        'FROM NCMAtributos NAT JOIN AtributosNCM ANC ON ANC.Codigo = NAT.Atributo ' +
        'LEFT JOIN ProdutosAtributos PAT ON PAT.Codigo_Mercadoria = 10 AND PAT.NCM = NAT.NCM AND PAT.Atributo = NAT.Atributo ' +
        'WHERE NAT.NCM = ''65061090'' ORDER BY ANC.Codigo';
      UpdateSql := TFDUpdateSQL.Create(Products);
      UpdateSql.Connection := Connection;
      UpdateSql.ModifySQL.Text :=
        'INSERT INTO ProdutosAtributos (Codigo_Mercadoria,NCM,Atributo,Valor) VALUES (:OLD_prodId,:OLD_ncm,:OLD_atributo,:NEW_valor) ' +
        'ON CONFLICT (Codigo_Mercadoria,NCM,Atributo) DO UPDATE SET Valor = excluded.Valor';
      Products.qryATT.UpdateObject := UpdateSql;
      Products.qryATT.Open;
      Products.qryATTAtributo := Products.qryATT.FieldByName('atributo') as TStringField;
      Products.qryATTvalor := Products.qryATT.FieldByName('valor') as TStringField;
      Products.qryATTvalor.ReadOnly := False;
      Products.qryATTformaPreenchimento := Products.qryATT.FieldByName('formaPreenchimento') as TStringField;
      ChangeAttribute('ATT_15900', 'False');
      ChangeAttribute('ATT_TEXT', 'capacete');
      Products.SaveAttributes([11, 12, 11, 13, 15]);
      for var Id in [10, 11, 12] do
      begin
        Check(ReadValue(Id, 'ATT_15900') = 'false', 'Boolean not copied for product ' + Id.ToString);
        Check(ReadValue(Id, 'ATT_TEXT') = 'capacete', 'Text not copied for product ' + Id.ToString);
      end;
      Check(ReadValue(11, 'ATT_EMPTY') = 'preservar', 'Unfilled optional attribute overwritten');
      Check(ReadValue(13, 'ATT_TEXT') = 'outra NCM', 'Another NCM changed');
      Check(ReadValue(14, 'ATT_TEXT') = 'fora do filtro', 'Unlisted product changed');
      Check(ReadValue(15, 'ATT_TEXT') = 'outra modalidade', 'Inapplicable attribute copied');
      Check(Products.qryEPRprodId.AsInteger = 10, 'Current product moved');
      Check(Products.qryATTAtributo.AsString = 'ATT_TEXT', 'Current attribute moved');
      Check(Products.qryATT.ChangeCount = 0, 'Source cache remains dirty after successful save');
      Writeln('PASS: batch inserts/updates same-NCM listed products and preserves other NCMs, filters, modes and selection');
      ChangeAttribute('ATT_TEXT', 'somente atual');
      Products.SaveAttributes(nil);
      Check(ReadValue(10, 'ATT_TEXT') = 'somente atual', 'Ungrouped save did not save source');
      Check(ReadValue(11, 'ATT_TEXT') = 'capacete', 'Ungrouped save changed another product');
      Writeln('PASS: ungrouped saving affects only the current product');
      ChangeAttribute('ATT_EMPTY', 'valor anterior');
      Products.SaveAttributes(nil);
      ChangeAttribute('ATT_EMPTY', '', True);
      Products.SaveAttributes([11, 12]);
      Check((ReadValue(11, 'ATT_EMPTY') = '<NULL>') or (ReadValue(11, 'ATT_EMPTY') = ''),
        'Explicit clearing left a nonempty value on the target');
      Check(ReadValue(10, 'ATT_EMPTY') = ReadValue(11, 'ATT_EMPTY'), 'Source and target clearing differ');
      Writeln('PASS: explicitly cleared attributes are propagated');
      Connection.ExecSQL('CREATE TRIGGER fail_batch BEFORE INSERT ON ProdutosAtributos WHEN NEW.Codigo_Mercadoria = 12 AND NEW.Atributo = ''ATT_TEXT'' BEGIN SELECT RAISE(ABORT, ''simulated write failure''); END');
      var BeforeTargetText := ReadValue(11, 'ATT_TEXT');
      ChangeAttribute('ATT_15900', 'true');
      ChangeAttribute('ATT_TEXT', 'nao pode persistir');
      var Failed := False;
      try Products.SaveAttributes([11, 12]); except on E: Exception do Failed := True; end;
      Check(Failed, 'Expected database failure was not propagated');
      Check(not Connection.InTransaction, 'Transaction was not rolled back');
      Check(ReadValue(10, 'ATT_TEXT') = 'somente atual', 'Source partially persisted');
      Check(ReadValue(11, 'ATT_TEXT') = BeforeTargetText, 'Target partially persisted');
      Check(ReadValue(11, 'ATT_15900') = 'false', 'Earlier attribute was not rolled back');
      Check(Products.qryATT.ChangeCount > 0, 'Failed save discarded pending edits');
      Writeln('PASS: failure rolls back the whole batch and retains pending edits');
    except
      on E: Exception do begin Writeln('FAIL: ', E.ClassName, ': ', E.Message); ExitCode := 1; end;
    end;
  finally
    Products.Free;
    Connection.Free;
  end;
end.
