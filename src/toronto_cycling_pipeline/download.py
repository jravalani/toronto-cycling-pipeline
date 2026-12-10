import os
import zipfile
import requests

# the parts of the address
base_url = "https://ckan0.cf.opendata.inter.prod-toronto.ca"
path = "/api/3/action/package_show"

# the question we send along: which dataset do we want?
parameters = {"id": "bike-share-toronto-ridership-data"}

# send the request
reply = requests.get(base_url + path, params=parameters)
print(reply.status_code)

# turn the reply into a dictionary
data = reply.json()

# get the list of files
files = data["result"]["resources"]
print(len(files))

# find the 2026 file and save its url
for file in files:
    if file["name"] == "bikeshare-ridership-2026.zip":
        url = file["url"]

# download the file
download = requests.get(url)

# save it to disk
with open("data/raw/bikeshare-ridership-2026.zip", "wb") as output:
    output.write(download.content)

# unzip it into the same folder
with zipfile.ZipFile("data/raw/bikeshare-ridership-2026.zip") as zip_file:
    zip_file.extractall("data/raw")

# delete the zip file afterwards
os.remove("data/raw/bikeshare-ridership-2026.zip")