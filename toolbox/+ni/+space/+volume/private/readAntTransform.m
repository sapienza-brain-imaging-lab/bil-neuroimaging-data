function T = readAntTransform (file)
	arguments
		file(1,1)	string {mustBeFile}
	end

	info = h5info(file);
	info = info.Groups(strcmp([info.Groups.Name], "/TransformGroup"));

	T = ni.space.volume.AffineTransform.empty;
	for i=1:length(info.Groups)
		T = [T, ...
			readTransformGroup(file, info.Groups(i).Name, ...
			string({info.Groups(i).Datasets.Name})) ...
			]; %#ok<AGROW>
	end

end

function transform = readTransformGroup (file, path, name)
	type = string(missing);
	params = [];
	fixed = [];
	for i=1:length(name)
		data = h5read(file, path + "/" + name(i));
		if name(i) == "TransformType"
			type = data;
		elseif name(i) == "TransformFixedParameters"
			fixed = double(data);
		elseif name(i) == "TransformParameters"
			params = double(data);
		end
	end

	transform = ni.space.volume.AffineTransform.empty;
	if ~isempty(params) && ~isempty(fixed) && endsWith(type, "3_3")
		if startsWith(type, "AffineTransform_")
			transform = readAffineTransform(params, fixed);
		elseif startsWith(type, "DisplacementFieldTransform_")
			transform = readDisplacementField(params, fixed);
		end
	end
end

function T = readAffineTransform (params, fixed)
	A = reshape(params(1:9), 3, 3)';
	t = params(10:12);
	c = fixed(1:3);

	% 2. Conversione da LPS a RAS
	% Cambiamo segno agli elementi delle prime due righe e delle prime due colonne di A
	L = diag([-1, -1, 1]);
	A_ras = L * A * L;

	% Cambiamo segno alle prime due componenti di traslazione e centro
	t_ras = L * t;
	c_ras = L * c;

	% 3. Costruzione Matrice 4x4 in spazio RAS
	offset_ras = t_ras + c_ras - (A_ras * c_ras);

	M_ras = eye(4);
	M_ras(1:3, 1:3) = A_ras;
	M_ras(1:3, 4) = offset_ras;
	T = ni.space.volume.AffineTransform(M_ras);
end

function T = readDisplacementField (params, fixed)
	origin_lps = fixed(4:6);
	spacing    = fixed(7:9);
	dir_lps    = reshape(fixed(10:18), 3, 3)'; % ITK è row-major

	% Matrice di cambio base LPS -> RAS
	L = diag([-1, -1, 1, 1]);

	% Matrice Direction * Spacing
	D = dir_lps .* spacing';

	% Matrice 4x4 ITK (0-based, LPS)
	M0_lps = eye(4);
	M0_lps(1:3, 1:3) = D;
	M0_lps(1:3, 4) = origin_lps;

	% Convertiamo a RAS
	% (L * M0_lps) cambia l'output in RAS,
	% Moltiplicare a destra per L riporta la coerenza se necessario,
	% ma noi vogliamo la trasformazione finale:
	M_ras_0based = L * M0_lps;

	% Correzione per indici MATLAB 1-based (Shift di -1)
	% Equivale a: M_spm = M_ras_0based * [I 0; -1 1]
	T_shift = eye(4);
	T_shift(1:3, 4) = -1;

	space = ni.space.volume.Volume(fixed(1:3));
	space.dataSpace = "Mni152";
	space.matrix = M_ras_0based * T_shift;
	T = ni.space.volume.DeformationField(space);

	params = reshape(params, 3, [])';
	params(:,1:2) = -params(:,1:2); % LPS -> RAS
	T.deformation = reshape(params, [space.numVoxels, 3]);
end