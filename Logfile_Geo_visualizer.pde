import java.text.SimpleDateFormat;

PImage world;
PImage worldProcessed;
PImage bluemarble;
PImage bluemarbleResized;
PImage night;
PImage nightResized;
PShape pin;
PShape sphere;
PShader blur;
PShader edge;

LogRow[] data;

int LOADING = 0;
int LOGFILE = 1;
int GEOCODING = 2;
int DONE = 3;

int state = LOADING;

int count = 0;
int total = 0;
float a = 0;

HashMap<Long, IpDB> ipdatabase;

void setup() {  
  size(400, 450, P3D);
  pin = loadShape("pin (1).svg");
  world = loadImage("world.png");
  
  frameRate(25);
  initGlobe();

  Thread t = new Thread() {
    public void run() {
      state = LOADING;
      ipdatabase = parseIpDatabase("hip_ip4_city_lat_lng (1).csv");
      state = LOGFILE;
      String[] log = loadStrings("access (2).log");
      data = parseLogfile(log);
      state = GEOCODING;
      geoCode(data);
      state = DONE;
    }
  };
  t.start();
}

void initGlobe() {
  // === Process World Texture ===
  PGraphics g = createGraphics(700, 349);
  g.beginDraw();
  PImage tmp = loadImage("world.png");
  tmp.filter(INVERT);
  g.tint(100, 255, 0);
  g.image(tmp, 0, 0);
  g.endDraw();
  
  worldProcessed = g.get(0, 0, 700, 349);
  
  // === Load dan Resize Texture Lain ===
  bluemarble = loadImage("bluemarble.jpg");
  night = loadImage("night.jpg");
  
  // Resize semua texture ke ukuran yang sama
  bluemarbleResized = createImage(700, 349, RGB);
  bluemarbleResized.copy(bluemarble, 0, 0, bluemarble.width, bluemarble.height, 
                          0, 0, 700, 349);
  
  nightResized = createImage(700, 349, RGB);
  nightResized.copy(night, 0, 0, night.width, night.height, 
                     0, 0, 700, 349);
  
  // Buat sphere dengan texture processed
  sphere = makeSphere(150, 5, worldProcessed);
  
  edge = loadShader("edges.glsl");
  blur = loadShader("blur.glsl");
}

HashMap<Long, IpDB> parseIpDatabase(String filename) {
  String[] raw = loadStrings(filename);
  
  if (raw == null || raw.length == 0) {
    println("ERROR: IP database file not found or empty!");
    return new HashMap<Long, IpDB>();
  }
  
  total = raw.length;
  HashMap<Long, IpDB> map = new HashMap<Long, IpDB>(total);
  int successCount = 0;
  
  for (int i = 0; i < raw.length; i++) {
    count = i;
    try {
      String[] parts = raw[i].split(",");
      if (parts.length >= 4) {
        long ipblock = Long.parseLong(parts[0].trim());
        map.put(ipblock, new IpDB(ipblock, parts[2].trim(), parts[3].trim()));
        successCount++;
      }
    } catch (Exception e) {
      // Skip invalid lines
    }
  }
  
  println("IP Database loaded: " + successCount + " entries");
  return map;
}

LogRow[] parseLogfile(String rows[]) {
  
  if (rows == null || rows.length == 0) {
    println("ERROR: Log file is empty!");
    return new LogRow[0];
  }
  
  total = rows.length;
  SimpleDateFormat sdf = new SimpleDateFormat("dd/MMM/yyyy:HH:mm:ss Z");
  ArrayList<LogRow> tempList = new ArrayList<LogRow>();
  
  for (int i = 0; i < rows.length; i++) {
    count = i;
    
    if (rows[i] == null || rows[i].trim().isEmpty()) {
      continue;
    }
    
    String[] m = match(rows[i], "(\\d+\\.\\d+\\.\\d+\\.\\d+) - - \\[(.*)\\]");
    
    if (m != null && m.length >= 3) {        
      try {
        long time = sdf.parse(m[2]).getTime();
        tempList.add(new LogRow(m[1], time));
      } catch (Exception e) {
        // Skip invalid entries
      }
    }
  }
  
  LogRow[] res = new LogRow[tempList.size()];
  tempList.toArray(res);
  
  println("Logfile parsed: " + res.length + " valid entries");
  return res;
}

IpDB findIP(long ip) {
  return ipdatabase.get(ip);
}

void geoCode(LogRow[] data) {
  
  if (data == null || data.length == 0) {
    println("ERROR: No data to geocode!");
    return;
  }
  
  total = data.length;
  int foundCount = 0;
  
  for (int i = 0; i < data.length; i++) {
    count = i;
    
    if (data[i] == null || data[i].ip == null) {
      continue;
    }
    
    String[] block = data[i].ip.split("\\.");
    
    if (block.length != 4) {
      continue;
    }
    
    try {
      long ip = Long.parseLong(block[0]) * 256L * 256L * 256L + 
                Long.parseLong(block[1]) * 256L * 256L + 
                Long.parseLong(block[2]) * 256L;
      
      IpDB r = findIP(ip);
      
      if (r != null && r.lat != null && r.lon != null) {
        data[i].setLatLon(r.lat, r.lon);
        foundCount++;
      }
    } catch (Exception e) {
      // Skip invalid IPs
    }
  }
  
  println("Geocoding complete: " + foundCount + "/" + data.length + " found");
}

void draw() {
  background(0);
  hint(ENABLE_DEPTH_TEST);
  drawGlobe();
  hint(DISABLE_DEPTH_TEST);
  noLights();
  
  if (state < DONE) {
    stroke(0, 200);
    strokeWeight(2);
    fill(200, 200);
    rect(25, 150, 350, 50);
    noStroke();
    fill(255);
    
    //Validasi total > 0
    if (total > 0 && count >= 0) {
      float progress = constrain(map(count, 0, total, 0, 340), 0, 340);
      rect(30, 155, progress, 40);
    }

    fill(0);
    String msg = "";
    if (state == LOADING) {
      msg = "loading database ...";
    } else if (state == LOGFILE) {
      msg = "parsing logfile ...";
    } else if (state == GEOCODING) {
      msg = "geocoding ip addresses ...";
    }

    text(msg, 35, 190);
  }
  
  fill(255, 0, 0);

  if (state == DONE && data != null && data.length > 0) {
    noStroke();
    fill(0);
    rect(0, 400, width, 50);
    stroke(255, 255, 0, 5);
    
    long mints = Long.MAX_VALUE;
    long maxts = Long.MIN_VALUE;
    
    for (int i = 0; i < data.length; i++) {
      if (data[i] != null && data[i].timestamp > 0) {
        if (data[i].timestamp < mints) mints = data[i].timestamp;
        if (data[i].timestamp > maxts) maxts = data[i].timestamp;
      }
    }
    
    if (mints != Long.MAX_VALUE && maxts != Long.MIN_VALUE && maxts > mints) {
      for (int i = 0; i < data.length; i++) {
        if (data[i] != null && data[i].timestamp > 0) {
          float pos = map(data[i].timestamp, mints, maxts, 0, width);
          line(pos, 400, pos, 450);
        }
      }
    }
  }
}

void drawGlobe() {
  pushMatrix();
  translate(width/2, (height-50)/2);
  lights();
  pushMatrix();
  rotateX(radians(-30));
  rotateY(a);
  
  a += 0.01;   

  shape(sphere);
  drawPins();

  popMatrix();
  popMatrix();
  
  if (!satelite) {
    filter(edge);
    filter(blur);
  }
}

void drawPins() {
  float pinLength = 160;
  
  if (state == DONE && data != null) {
    strokeWeight(2);
    stroke(255, 250, 0, 200);
    
    for (int i = 0; i < data.length; i++) {
      if (data[i] == null || 
          data[i].lat == null || 
          data[i].lon == null ||
          data[i].lat.isEmpty() ||
          data[i].lon.isEmpty()) {
        continue;
      }
      
      try {
        float latValue = float(data[i].lat);
        float lonValue = float(data[i].lon);
        
        if (latValue < -90 || latValue > 90 || 
            lonValue < -180 || lonValue > 180 ||
            Float.isNaN(latValue) || Float.isNaN(lonValue)) {
          continue;
        }
        
        float la = map(latValue, 90, -90, 0, 180);
        float lo = map(lonValue, 180, -180, 0, 360);
        
        if (Float.isNaN(la) || Float.isNaN(lo)) {
          continue;
        }

        float sini = sin(radians(la));
        float cosi = cos(radians(la));
        float sinj = sin(radians(lo));
        float cosj = cos(radians(lo));
        
        beginShape(LINES);
        vertex(0, 0, 0);
        vertex(pinLength * cosj * sini, 
               pinLength * -cosi, 
               pinLength * sinj * sini);
        endShape();
        
      } catch (Exception e) {
        continue;
      }
    }
  }    
}

PShape makeSphere(int R, int step, PImage tex) {
  PShape s = createShape();

  s.beginShape(QUAD_STRIP);
  s.texture(tex);
  s.stroke(0, 0, 255);
  s.strokeWeight(2);
  
  for (int i = 0; i < 180; i += step) {
    float sini = sin(radians(i));
    float cosi = cos(radians(i));
    float sinip = sin(radians(i + step));
    float cosip = cos(radians(i + step));

    for (int j = 0; j <= 360; j += step) {
      float sinj = sin(radians(j));
      float cosj = cos(radians(j));

      s.normal(cosj * sini, -cosi, sinj * sini);
      s.vertex(R * cosj * sini, R * -cosi, R * sinj * sini, 
               tex.width - j * tex.width / 360, i * tex.height / 180);           

      s.normal(cosj * sinip, -cosip, sinj * sinip);
      s.vertex(R * cosj * sinip, R * -cosip, R * sinj * sinip, 
               tex.width - j * tex.width / 360, (i + step) * tex.height / 180);
    }
  }

  s.endShape();  
  return s;
} 

boolean satelite = false;

void keyPressed() {
  if (key == '1') {
    //World dengan wireframe
    satelite = false;
    try {
      sphere.setTexture(worldProcessed);
      sphere.setStroke(true);
      sphere.setStroke(color(0, 0, 255));
    } catch (Exception e) {
      println("ERROR switching to world texture: " + e.getMessage());
    }
  } 
  else if (key == '2') {
    //Bluemarble
    satelite = true;
    try {
      sphere.setTexture(bluemarbleResized);  // ✅ Gunakan versi resized
      sphere.setStroke(false);
    } catch (Exception e) {
      println("ERROR switching to bluemarble texture: " + e.getMessage());
    }
  } 
  else if (key == '3') {
    //Night
    satelite = true;
    try {
      sphere.setTexture(nightResized);  // ✅ Gunakan versi resized
      sphere.setStroke(false);
    } catch (Exception e) {
      println("ERROR switching to night texture: " + e.getMessage());
    }
  }
}
