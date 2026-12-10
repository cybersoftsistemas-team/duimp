unit _2026_12_08_00000001_expand_catalog_attribute_text;

interface

uses
  cbsMigrations.Support.Migration;

type
  ExpandCatalogAttributeText = class(TMigration)
  protected
    procedure Up(const ASchema: IMigrationBuilder); override;
    procedure Down(const ASchema: IMigrationBuilder); override;
  end;

implementation

uses
  System.SysUtils,
  duimp.inf.Database.MigrationContext;

procedure ExpandText(const ASchema: IMigrationBuilder; const ATable, AColumn: string);
begin
  // Preserve the column collation and nullability. COLLATE expects the bare name from sys.columns.
  ASchema.Sql(Format(
    'DECLARE @Statement nvarchar(max); ' +
    'SELECT @Statement = N''ALTER TABLE [dbo].[%s] ALTER COLUMN [%s] '' + ' +
    '  CASE WHEN system_type_id IN (231, 239) THEN N''nvarchar(4000)'' ELSE N''varchar(4000)'' END + ' +
    '  N'' COLLATE '' + collation_name + CASE WHEN is_nullable = 1 THEN N'' NULL'' ELSE N'' NOT NULL'' END ' +
    'FROM sys.columns WHERE object_id = OBJECT_ID(N''dbo.%s'', N''U'') AND name = N''%s'' AND max_length <> -1 ' +
    'AND ((system_type_id IN (167, 175) AND max_length < 4000) OR (system_type_id IN (231, 239) AND max_length < 8000)); ' +
    'IF @Statement IS NOT NULL EXEC sys.sp_executesql @Statement;',
    [ATable, AColumn, ATable, AColumn]));
end;

procedure ExpandCatalogAttributeText.Up(const ASchema: IMigrationBuilder);
begin
  ExpandText(ASchema, 'AtributosNCM', 'Nome_Apresentacao');
  ExpandText(ASchema, 'AtributosNCM', 'Nome_Atributo');
  ExpandText(ASchema, 'AtributosNCM', 'Orientacao_Preenchimento');
  ExpandText(ASchema, 'DominiosAtt', 'Descricao');
end;

procedure ExpandCatalogAttributeText.Down(const ASchema: IMigrationBuilder);
begin
  // The previous widths vary by installation. Keep the larger columns and preserve imported data.
end;

initialization
  RegisterMigration(TRegisterMigration, ExpandCatalogAttributeText);

end.
