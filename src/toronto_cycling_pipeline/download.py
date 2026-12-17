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

# go through every file in the list
for file in files:
    # only keep the ones that are zip files
    if file["name"].endswith(".zip"):
        # where this zip file will be saved
        zip_path = "data/raw/" + file["name"]

        # only download it if it is not on disk already
        if not os.path.exists(zip_path):
            download = requests.get(file["url"])
            with open(zip_path, "wb") as output:
                output.write(download.content)

        # unzip it into the same folder
        with zipfile.ZipFile(zip_path) as zip_file:
            zip_file.extractall("data/raw")

        # delete the zip file afterwards
        os.remove(zip_path)

        # show which one is done
        print("done", file["name"])


# # download the file
# download = requests.get(url)

# # save it to disk
# with open("data/raw/bikeshare-ridership-2026.zip", "wb") as output:
#     output.write(download.content)

# # unzip it into the same folder
# with zipfile.ZipFile("data/raw/bikeshare-ridership-2026.zip") as zip_file:
#     zip_file.extractall("data/raw")

# # delete the zip file afterwards
# os.remove("data/raw/bikeshare-ridership-2026.zip")
