import csv
import os

# make the folder for repaired files
os.makedirs("data/fixed", exist_ok=True)

# count how many rows we repair
fixed = 0

# read the original, write a repaired copy
with open("data/raw/2020-10.csv", newline="") as source, open("data/fixed/2020-10.csv", "w", newline="") as output:
    writer = csv.writer(output)

    for row in csv.reader(source):
        # broken rows have 9 values: trip id and duration are stuck together
        if len(row) == 9:
            row = [row[0][:8], row[0][8:]] + row[1:]
            fixed = fixed + 1

        # write every row, repaired or not
        writer.writerow(row)

print(f"repaired {fixed} rows in 2020-10.csv")