function C = collection (fileName)
	arguments
		fileName(1,1)		string
	end

	C = xmldecode(fileName, 'ni.reference.Collection');
end
