import argparse
import csv
import datetime
import os
import sys


def clean_cell(val):
    if val is None:
        return ""
    if isinstance(val, datetime.datetime):
        s = val.isoformat(sep=" ")
    elif isinstance(val, datetime.date):
        s = val.isoformat()
    elif isinstance(val, bool):
        s = "TRUE" if val else "FALSE"
    else:
        s = str(val)
    return s.replace("\r\n", " ").replace("\r", " ").replace("\n", " ")


def trim_table(rows):
    while rows and not any(c != "" for c in rows[-1]):
        rows.pop()
    max_col = max((i + 1 for r in rows for i, c in enumerate(r) if c != ""), default=0)
    return [r[:max_col] for r in rows]


def read_openpyxl(path, sheet_name=None, list_only=False):
    import openpyxl

    wb = openpyxl.load_workbook(path, read_only=True, data_only=True)
    try:
        names = list(wb.sheetnames)
        if list_only:
            return names, []
        target = sheet_name or (names[0] if names else None)
        if target not in names:
            raise ValueError(f"Unknown sheet: {target}")
        ws = wb[target]
        rows = []
        for raw_row in ws.iter_rows(values_only=True):
            cleaned = [clean_cell(v) for v in raw_row]
            while cleaned and cleaned[-1] == "":
                cleaned.pop()
            rows.append(cleaned)
        return names, trim_table(rows)
    finally:
        wb.close()


def read_xlrd(path, sheet_name=None, list_only=False):
    import xlrd

    wb = xlrd.open_workbook(path)
    names = wb.sheet_names()
    if list_only:
        return names, []
    target = sheet_name or (names[0] if names else None)
    if target not in names:
        raise ValueError(f"Unknown sheet: {target}")
    sh = wb.sheet_by_name(target)
    rows = []
    for r in range(sh.nrows):
        row = []
        for c in range(sh.ncols):
            ctype = sh.cell_type(r, c)
            val = sh.cell_value(r, c)
            if ctype == xlrd.XL_CELL_EMPTY:
                row.append("")
            elif ctype == xlrd.XL_CELL_DATE:
                row.append(clean_cell(xlrd.xldate_as_datetime(val, wb.datemode)))
            elif ctype == xlrd.XL_CELL_BOOLEAN:
                row.append("TRUE" if val else "FALSE")
            elif ctype == xlrd.XL_CELL_NUMBER and isinstance(val, float) and val.is_integer():
                row.append(str(int(val)))
            else:
                row.append(clean_cell(val))
        rows.append(row)
    return names, trim_table(rows)


def read_odf(path, sheet_name=None, list_only=False):
    from odf import teletype
    from odf.opendocument import load
    from odf.table import Table, TableCell, TableRow
    from odf.text import P

    doc = load(path)
    tables = doc.spreadsheet.getElementsByType(Table)
    names = [t.getAttribute("name") or f"Sheet{i + 1}" for i, t in enumerate(tables)]
    if list_only:
        return names, []
    target = sheet_name or (names[0] if names else None)
    if target not in names:
        raise ValueError(f"Unknown sheet: {target}")
    table = tables[names.index(target)]
    rows = []
    pending_empty_rows = 0
    for row_el in table.getElementsByType(TableRow):
        repeat_rows = int(row_el.getAttribute("numberrowsrepeated") or 1)
        row_vals = []
        pending_empty_cols = 0
        for child in row_el.childNodes:
            if getattr(child, "qname", None) != TableCell().qname:
                continue
            repeat_cols = int(child.getAttribute("numbercolumnsrepeated") or 1)
            paras = child.getElementsByType(P)
            if paras:
                text = " ".join(teletype.extractText(p) for p in paras)
            else:
                text = teletype.extractText(child)
            if text == "" and child.getAttribute("valuetype") in ("date", "time"):
                text = child.getAttribute("datevalue") or child.getAttribute("timevalue") or ""
            val = clean_cell(text)
            if val == "":
                pending_empty_cols += repeat_cols
            else:
                if pending_empty_cols:
                    row_vals.extend([""] * pending_empty_cols)
                    pending_empty_cols = 0
                row_vals.extend([val] * repeat_cols)
        if row_vals:
            if pending_empty_rows:
                rows.extend([[] for _ in range(pending_empty_rows)])
                pending_empty_rows = 0
            for _ in range(repeat_rows):
                rows.append(list(row_vals))
        else:
            pending_empty_rows += repeat_rows
    return names, trim_table(rows)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description="Convert spreadsheet sheets to CSV.")
    parser.add_argument("--list", action="store_true", help="Print sheet names")
    parser.add_argument("--sheet", help="Sheet name to export (default: first)")
    parser.add_argument("file", help="Path to .xlsx/.xlsm/.xls/.ods file")
    args = parser.parse_args()

    ext = os.path.splitext(args.file)[1].lower()
    try:
        if ext in (".xlsx", ".xlsm", ".xltx", ".xltm"):
            names, rows = read_openpyxl(args.file, args.sheet, args.list)
        elif ext == ".xls":
            names, rows = read_xlrd(args.file, args.sheet, args.list)
        elif ext == ".ods":
            names, rows = read_odf(args.file, args.sheet, args.list)
        else:
            raise ValueError(f"Unsupported spreadsheet extension: {ext}")
    except Exception as exc:
        print(f"geo-sheet: {exc}", file=sys.stderr)
        sys.exit(1)

    if args.list:
        for name in names:
            print(name)
        return

    writer = csv.writer(sys.stdout, lineterminator="\n")
    for row in rows:
        writer.writerow(row)


if __name__ == "__main__":
    main()
